require "fileutils"
require "json"
require "minitest/autorun"
require "open3"
require "tmpdir"
require "yaml"

class PackageTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)

  def setup
    jobs = YAML.load_file(File.join(ROOT, ".github/workflows/release.yml")).fetch("jobs")
    steps = jobs.fetch("package").fetch("steps")
    @stage = steps.find { |step| step["name"] == "Stage addon folder" }.fetch("run")
    @zip = steps.find { |step| step["name"] == "Create installable ZIP" }.fetch("run")
    @upload = steps.find { |step| step["uses"]&.start_with?("actions/upload-artifact@") }.fetch("with")
    deploy = steps.find { |step| step["name"] == "Deploy to CurseForge" }
    @deploy = deploy.fetch("run")
    @deploy_condition = deploy.fetch("if")
    @tag = jobs.fetch("tag-version").fetch("steps").find { |step| step["id"] == "create-tag" }.fetch("run")
  end

  def test_artifact_contains_addon_folder_directly
    Dir.mktmpdir do |dir|
      FileUtils.cp_r(File.join(ROOT, "ForeverGearSwitcher"), dir)
      _, error, status = Open3.capture3({ "TAG" => "1.4.0" }, "bash", "-e", "-o", "pipefail", "-c", @stage, chdir: dir)
      assert status.success?, error

      artifact_root = File.join(dir, @upload.fetch("path"))
      assert File.directory?(artifact_root), "artifact must upload a directory rather than a ZIP"
      archive = File.join(dir, "artifact.zip")
      _, error, status = Open3.capture3("zip", "-qr", archive, ".", chdir: artifact_root)
      assert status.success?, error
      entries, error, status = Open3.capture3("unzip", "-Z1", archive)
      assert status.success?, error
      files = entries.lines.map(&:strip).reject { |entry| entry.end_with?("/") }
      expected = Dir.glob("ForeverGearSwitcher/**/*", base: dir).select { |path| File.file?(File.join(dir, path)) }
      assert_equal expected.sort, files.map { |path| path.delete_prefix("./") }.sort
      refute files.any? { |path| path.downcase.end_with?(".zip") }
    end
  end

  def test_tag_with_slash_is_rejected
    _, _, status = Open3.capture3({ "TAG" => "release/test" }, "bash", "-e", "-o", "pipefail", "-c", @stage)
    refute status.success?
  end

  def test_existing_tag_can_be_retried_but_does_not_publish_from_later_commit
    Dir.mktmpdir do |dir|
      repo, origin, first_commit = release_repo(dir)
      output = File.join(dir, "output")

      2.times do
        File.write(output, "")
        command(repo, "bash", "-eo", "pipefail", "-c", @tag,
                env: { "GITHUB_SHA" => first_commit, "GITHUB_OUTPUT" => output })
        assert_equal ["tag=2.3.4", "publish=true"], File.readlines(output, chomp: true)
      end

      command(repo, "git", "commit", "--no-gpg-sign", "--allow-empty", "-qm", "Unrelated change")
      next_commit = command(repo, "git", "rev-parse", "HEAD").strip
      File.write(output, "")
      command(repo, "bash", "-eo", "pipefail", "-c", @tag,
              env: { "GITHUB_SHA" => next_commit, "GITHUB_OUTPUT" => output })
      assert_equal ["tag=2.3.4"], File.readlines(output, chomp: true)
      assert_equal "#{first_commit}\trefs/tags/2.3.4",
                   command(repo, "git", "ls-remote", "--refs", "origin", "refs/tags/2.3.4").strip
    end
  end

  def test_manual_run_inputs
    Dir.mktmpdir do |dir|
      repo, _, first_commit = release_repo(dir)
      output = File.join(dir, "output")
      run = lambda do |sha, version, create, deploy|
        File.write(output, "")
        env = { "GITHUB_EVENT_NAME" => "workflow_dispatch", "GITHUB_SHA" => sha, "GITHUB_OUTPUT" => output,
                "INPUT_VERSION" => version, "INPUT_CREATE_TAG" => create, "INPUT_DEPLOY" => deploy }
        _, _, status = Open3.capture3(env, "bash", "-eo", "pipefail", "-c", @tag, chdir: repo)
        [status.success?, File.readlines(output, chomp: true)]
      end

      assert_equal [false, []], run.(first_commit, "2.3.4", "false", "true"), "missing tag without Create tag"
      assert_equal [false, []], run.(first_commit, "2.3", "true", "false"), "invalid semver"
      assert_equal [false, []], run.(first_commit, "2.3.5", "true", "false"), "version differs from TOC"
      assert_equal [true, ["tag=2.3.4"]], run.(first_commit, "", "true", "false")
      assert_equal [true, ["tag=2.3.4"]], run.(first_commit, "2.3.4", "false", "false")

      command(repo, "git", "commit", "--no-gpg-sign", "--allow-empty", "-qm", "Later change")
      next_commit = command(repo, "git", "rev-parse", "HEAD").strip
      assert_equal [false, []], run.(next_commit, "2.3.4", "true", "true"), "tag exists at another commit"
      assert_equal [true, ["tag=2.3.4", "publish=true"]], run.(next_commit, "2.3.4", "false", "true")
    end
  end

  def test_beta_tag_is_accepted_and_published_as_beta
    Dir.mktmpdir do |dir|
      repo, _, sha = release_repo(dir, version: "2.3.4-beta.1")
      output = File.join(dir, "output")
      command(repo, "bash", "-eo", "pipefail", "-c", @tag,
              env: { "GITHUB_SHA" => sha, "GITHUB_OUTPUT" => output })
      assert_equal ["tag=2.3.4-beta.1", "publish=true"], File.readlines(output, chomp: true)

      File.write(File.join(repo, "CHANGELOG.md"), "## 2.3.4-beta.1\n\n- Beta notes\n")
      curl = File.join(dir, "curl")
      File.write(curl, "#!/bin/bash\nprintf '%s\\0' \"$@\" > request\nprintf '%s\\n' '{\"id\":42}'\n")
      File.chmod(0o755, curl)
      env = { "TAG" => "2.3.4-beta.1", "PATH" => "#{dir}:#{ENV.fetch("PATH")}",
              "CURSEFORGE_PROJECT_ID" => "123", "CURSEFORGE_API_TOKEN" => "test-only" }
      command(repo, "bash", "-eo", "pipefail", "-c", @stage, env: env)
      command(repo, "bash", "-eo", "pipefail", "-c", @zip, env: env)
      command(repo, "bash", "-eo", "pipefail", "-c", @deploy, env: env)
      args = File.binread(File.join(repo, "request")).split("\0")
      metadata = JSON.parse(args.find { |arg| arg.start_with?("metadata=") }.delete_prefix("metadata="))
      assert_equal "beta", metadata.fetch("releaseType")
    end
  end

  def test_curseforge_upload_uses_installable_zip_and_full_changelog
    Dir.mktmpdir do |dir|
      FileUtils.cp_r(File.join(ROOT, "ForeverGearSwitcher"), dir)
      changelog = "## Unreleased\n\nDraft\n\n## 2.3.4\n\n- Release notes\n\n## 2.3.3\n\nOld notes\n"
      File.write(File.join(dir, "CHANGELOG.md"), changelog)
      curl = File.join(dir, "curl")
      File.write(curl, "#!/bin/bash\nprintf '%s\\0' \"$@\" > request\nprintf '%s\\n' '{\"id\":42}'\n")
      File.chmod(0o755, curl)
      env = {
        "TAG" => "2.3.4",
        "PATH" => "#{dir}:#{ENV.fetch("PATH")}",
        "CURSEFORGE_PROJECT_ID" => "123",
        "CURSEFORGE_API_TOKEN" => "test-only",
        "CURSEFORGE_GAME_VERSION_IDS" => "4,5"
      }

      command(dir, "bash", "-eo", "pipefail", "-c", @stage, env: env)
      command(dir, "bash", "-eo", "pipefail", "-c", @zip, env: env)
      command(dir, "bash", "-eo", "pipefail", "-c", @deploy, env: env)
      args = File.binread(File.join(dir, "request")).split("\0")
      assert_includes args, "https://wow.curseforge.com/api/projects/123/upload-file"
      assert_includes args, "X-Api-Token: test-only"
      assert_includes args, "file=@ForeverGearSwitcher-2.3.4.zip;type=application/zip"
      metadata = JSON.parse(args.find { |arg| arg.start_with?("metadata=") }.delete_prefix("metadata="))
      assert_equal "ForeverGearSwitcher-2.3.4.zip", metadata.fetch("displayName")
      assert_equal changelog, metadata.fetch("changelog")
      assert_equal "release", metadata.fetch("releaseType")
      assert_equal [4, 5], metadata.fetch("gameVersions")
      entries = command(dir, "unzip", "-Z1", "ForeverGearSwitcher-2.3.4.zip").lines.map(&:strip)
      assert_includes entries, "ForeverGearSwitcher/ForeverGearSwitcher.toc"
      assert entries.all? { |entry| entry.start_with?("ForeverGearSwitcher/") }
    end
  end

  def test_zip_is_created_for_preview_without_curseforge_deployment
    Dir.mktmpdir do |dir|
      FileUtils.cp_r(File.join(ROOT, "ForeverGearSwitcher"), dir)
      env = { "TAG" => "package-preview" }
      command(dir, "bash", "-eo", "pipefail", "-c", @stage, env: env)
      command(dir, "bash", "-eo", "pipefail", "-c", @zip, env: env)
      assert File.file?(File.join(dir, "ForeverGearSwitcher-package-preview.zip"))
      assert_equal "needs.tag-version.outputs.publish == 'true'", @deploy_condition
    end
  end

  def test_curseforge_upload_requires_notes_for_selected_version
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "CHANGELOG.md"), "## 2.3.3\n\n- Old notes\n")
      env = { "TAG" => "2.3.4", "CURSEFORGE_PROJECT_ID" => "123",
              "CURSEFORGE_API_TOKEN" => "test-only", "CURSEFORGE_GAME_VERSION_IDS" => "" }
      output, _, status = Open3.capture3(env, "bash", "-eo", "pipefail", "-c", @deploy, chdir: dir)
      refute status.success?
      assert_includes output, "CHANGELOG.md is missing release notes for 2.3.4"
    end
  end

  private

  def release_repo(dir, version: "2.3.4")
    origin = File.join(dir, "origin")
    repo = File.join(dir, "repo")
    FileUtils.mkdir_p(repo)
    command(dir, "git", "init", "-q", "--bare", origin)
    command(repo, "git", "init", "-q")
    command(repo, "git", "remote", "add", "origin", origin)
    command(repo, "git", "config", "user.name", "Test")
    command(repo, "git", "config", "user.email", "test@example.invalid")
    FileUtils.cp_r(File.join(ROOT, "ForeverGearSwitcher"), repo)
    File.write(File.join(repo, "ForeverGearSwitcher/ForeverGearSwitcher.toc"), "## Version: #{version}\n")
    command(repo, "git", "add", ".")
    command(repo, "git", "commit", "--no-gpg-sign", "-qm", "Release")
    [repo, origin, command(repo, "git", "rev-parse", "HEAD").strip]
  end

  def command(dir, *args, env: {})
    output, error, status = Open3.capture3(env, *args, chdir: dir)
    assert status.success?, "#{args.take(2).join(' ')}: #{error}\n#{output}"
    output
  end
end
