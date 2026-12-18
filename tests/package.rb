require "fileutils"
require "minitest/autorun"
require "open3"
require "tmpdir"
require "yaml"

class PackageTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)

  def setup
    steps = YAML.load_file(File.join(ROOT, ".github/workflows/package.yml"))
                .fetch("jobs").fetch("package").fetch("steps")
    @stage = steps.find { |step| step["name"] == "Stage addon folder" }.fetch("run")
    @upload = steps.find { |step| step["uses"]&.start_with?("actions/upload-artifact@") }.fetch("with")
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
end
