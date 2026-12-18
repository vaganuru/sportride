require "test_helper"
require "active_storage/service/database_service"

class DatabaseServiceTest < ActiveSupport::TestCase
  setup do
    @service = ActiveStorage::Service.configure(:database, { database: { service: "Database" } })
  end

  test "stores, reads, ranges and deletes files in the database" do
    data = "x" * 2_500_000
    checksum = OpenSSL::Digest::MD5.base64digest(data)
    @service.upload("photos/abc", StringIO.new(data), checksum: checksum)

    assert @service.exist?("photos/abc")
    assert_equal data, @service.download("photos/abc")
    chunks = []
    @service.download("photos/abc") { |chunk| chunks << chunk }
    assert_equal data, chunks.join
    assert_equal "xxx", @service.download_chunk("photos/abc", 0..2)

    @service.delete_prefixed("photos/")
    assert_not @service.exist?("photos/abc")
  end

  test "rejects corrupted uploads" do
    assert_raises(ActiveStorage::IntegrityError) do
      @service.upload("bad", StringIO.new("data"), checksum: "wrong")
    end
  end
end
