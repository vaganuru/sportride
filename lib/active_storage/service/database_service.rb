require "active_storage/service"

module ActiveStorage
  # Stores file bytes in the app's own database (table active_storage_db_files).
  #
  # Why: Render's free plan has no persistent disk, so photos saved to local disk vanish
  # on every restart. Keeping them in PostgreSQL keeps the demo working for free.
  # For real traffic, set ACTIVE_STORAGE_SERVICE=r2 (Cloudflare R2) — see config/storage.yml.
  #
  # Files are served through Rails (proxy mode), so no public URLs are needed.
  class Service::DatabaseService < Service
    CHUNK_SIZE = 1.megabyte

    class StoredFile < ActiveRecord::Base
      self.table_name = "active_storage_db_files"
    end

    def initialize(**)
    end

    def upload(key, io, checksum: nil, **)
      instrument :upload, key: key, checksum: checksum do
        data = io.read
        if checksum && OpenSSL::Digest::MD5.base64digest(data) != checksum
          raise ActiveStorage::IntegrityError
        end

        record = StoredFile.find_or_initialize_by(key: key)
        record.data = data
        record.created_at ||= Time.current
        record.save!
      end
    end

    def download(key, &block)
      data = find!(key).data
      if block_given?
        instrument :streaming_download, key: key do
          offset = 0
          while offset < data.bytesize
            yield data.byteslice(offset, CHUNK_SIZE)
            offset += CHUNK_SIZE
          end
        end
      else
        instrument(:download, key: key) { data }
      end
    end

    def download_chunk(key, range)
      instrument :download_chunk, key: key, range: range do
        find!(key).data.byteslice(range)
      end
    end

    def delete(key)
      instrument(:delete, key: key) { StoredFile.where(key: key).delete_all }
    end

    def delete_prefixed(prefix)
      instrument :delete_prefixed, prefix: prefix do
        StoredFile.where("key LIKE ?", "#{StoredFile.sanitize_sql_like(prefix)}%").delete_all
      end
    end

    def exist?(key)
      instrument(:exist, key: key) { |payload| payload[:exist] = StoredFile.exists?(key: key) }
    end

    private
      def find!(key)
        StoredFile.find_by(key: key) or raise ActiveStorage::FileNotFoundError
      end

      def private_url(*)
        raise NotImplementedError, "DatabaseService files are served through the Rails proxy"
      end

      def public_url(*)
        raise NotImplementedError, "DatabaseService files are served through the Rails proxy"
      end
  end
end
