require "minitest/autorun"
require "tmpdir"
require "fileutils"
require "open3"

class ArchitectureTest < Minitest::Test
  COMMAND = File.expand_path("../bin/architecture", __dir__)

  def test_rejects_missing_suffixes_plural_model_directories_and_services
    {
      "app/jobs/reindex.rb" => "framework suffix",
      "app/models/invoices/deliver.rb" => "owning record",
      "app/services/invoice_sender.rb" => "no service layer"
    }.each do |path, message|
      output, status = check(path)
      refute status.success?, output
      assert_includes output, message
    end
  end

  def test_accepts_conventional_files
    output, status = check("app/models/invoice/line_item.rb", "app/models/invoice.rb")
    assert status.success?, output
  end

  private

  def check(*paths)
    Dir.mktmpdir do |root|
      paths.each do |path|
        FileUtils.mkdir_p(File.join(root, File.dirname(path)))
        File.write(File.join(root, path), "")
      end
      Open3.capture2e(RbConfig.ruby, COMMAND, chdir: root)
    end
  end
end
