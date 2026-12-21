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
    @upload = steps.find { |step| step["uses"]&.start_with?("actions/upload-artifact@") }.fetch("with")
    @deploy = steps.find { |step| step["name"] == "Deploy to CurseForge" }.fetch("run")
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
      origin = File.join(dir, "origin")
      repo = File.join(dir, "repo")
      FileUtils.mkdir_p(repo)
      command(dir, "git", "init", "-q", "--bare", origin)
      command(repo, "git", "init", "-q")
      command(repo, "git", "remote", "add", "origin", origin)
      command(repo, "git", "config", "user.name", "Test")
      command(repo, "git", "config", "user.email", "test@example.invalid")
      FileUtils.cp_r(File.join(ROOT, "ForeverGearSwitcher"), repo)
      File.write(File.join(repo, "ForeverGearSwitcher/ForeverGearSwitcher.toc"), "## Version: 2.3.4\n")
      command(repo, "git", "add", ".")
      command(repo, "git", "commit", "--no-gpg-sign", "-qm", "Release")
      first_commit = command(repo, "git", "rev-parse", "HEAD").strip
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

  def test_curseforge_upload_uses_installable_zip_and_matching_release_notes
    Dir.mktmpdir do |dir|
      FileUtils.cp_r(File.join(ROOT, "ForeverGearSwitcher"), dir)
      File.write(File.join(dir, "CHANGELOG.md"), "## Unreleased\n\nDraft\n\n## 2.3.4\n\n- Release notes\n\n## 2.3.3\n\nOld notes\n")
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
      command(dir, "bash", "-eo", "pipefail", "-c", @deploy, env: env)
      args = File.binread(File.join(dir, "request")).split("\0")
      assert_includes args, "https://wow.curseforge.com/api/projects/123/upload-file"
      assert_includes args, "X-Api-Token: test-only"
      assert_includes args, "file=@ForeverGearSwitcher-2.3.4.zip;type=application/zip"
      metadata = JSON.parse(args.find { |arg| arg.start_with?("metadata=") }.delete_prefix("metadata="))
      assert_equal "- Release notes", metadata.fetch("changelog").strip
      assert_equal [4, 5], metadata.fetch("gameVersions")
      entries = command(dir, "unzip", "-Z1", "ForeverGearSwitcher-2.3.4.zip").lines.map(&:strip)
      assert_includes entries, "ForeverGearSwitcher/ForeverGearSwitcher.toc"
      assert entries.all? { |entry| entry.start_with?("ForeverGearSwitcher/") }
    end
  end

  private

  def command(dir, *args, env: {})
    output, error, status = Open3.capture3(env, *args, chdir: dir)
    assert status.success?, "#{args.take(2).join(' ')}: #{error}\n#{output}"
    output
  end
end
