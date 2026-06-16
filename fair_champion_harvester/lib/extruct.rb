module FAIRChampionHarvester
  class Extruct
    BINARY_CONTENT_TYPE = %r{
      application/pdf|application/octet-stream|
      image/|audio/|video/|
      application/zip|application/gzip|application/x-tar|
      application/msword|application/vnd\.
    }ix
    BINARY_MAGIC_BYTES = /\A(%PDF|PK\x03\x04|GIF8|\x89PNG|\xFF\xD8\xFF|\xD0\xCF|\x1F\x8B)/n
    ORA_BASE_URL = "https://ora.ox.ac.uk".freeze

    def self.do_extruct(meta, uri, content_type: nil, body_prefix: nil)
      if content_type&.match?(BINARY_CONTENT_TYPE)
        meta.comments << "INFO: Skipping extruct for #{uri} — " \
                         "binary content-type '#{content_type}' is not HTML-parseable.\n"
        return
      end
      if body_prefix&.match?(BINARY_MAGIC_BYTES)
        meta.comments << "INFO: Skipping extruct for #{uri} — binary file signature detected in response body.\n"
        return
      end
      meta.comments << "INFO:  Using 'extruct' to try to extract metadata from return value (message body) of #{uri}.\n"
      warn "begin open3"
      # binding.pry
      stdout, stderr, status = Open3.capture3(FAIRChampionHarvester::Utils::ExtructCommand + " " + uri)
      warn ""
      # sleep 5
      warn "open3 status: #{status} #{stdout}"
      result = stderr # absurd that the output comes over stderr!  LOL!

      # result = %x{#{FAIRChampionHarvester::Utils::ExtructCommand} #{uri} 2>&1}
      # $stderr.puts "\n\n\n\n\n\n\n#{result.class}\n\n#{result.to_s}\n\n#{@extruct_command} #{uri} 2>&1\n\n"
      # need to do some error checking here!
      if result.to_s.match(/(Failed\sto\sextract.*?)\n/)
        meta.comments << "WARN: extruct threw an error #{::Regexp.last_match(1)} when attempting to parse return value (message body) of #{uri}.\n"
        if result.to_s.match(/(ValueError:.*?)\n/)
          meta.comments << "WARN: extruct error was #{::Regexp.last_match(1)}\n"
        end
      elsif result.to_s.match(/^\s+?\{/) or result.to_s.match(/^\s+\[/) # this is JSON
        begin
          json = JSON.parse result
        rescue StandardError
          warn "json parsing failed!  This is bad!\n"
          meta.comments << "INFO: the extruct tool found non-parseable data at #{uri}.  Aborting attempt to read it\n"
          return
        end
        # $stderr.puts "\n\n\n\nFOUND JSON\n\n\n"
        # $stderr.puts "\n\n\n\nFOUND JSON-LD\n#{json["json-ld"]} content\n\n\n"
        meta.comments << "INFO: the extruct tool found parseable data at #{uri}\n"

        make_ora_jsonld_urls_absolute!(json["json-ld"], uri)
        Core.parse_rdf(meta, json["json-ld"].to_json, "application/ld+json") if json["json-ld"].any? # RDF
        meta.merge_hash(json["microdata"].first) if json["microdata"].any?
        meta.merge_hash(json["microformat"].first) if json["microformat"].any?
        meta.merge_hash(json["opengraph"].first) if json["opengraph"].any?
        Core.parse_rdf(meta, json["rdfa"].to_json, "application/ld+json") if json["rdfa"].any? # RDF

        meta.merge_hash(json.first) if json.first.is_a? Hash
      else
        meta.comments << "WARN: the extruct tool failed to find parseable data at #{uri}\n"
      end
    end

    def self.make_ora_jsonld_urls_absolute!(jsonld, uri)
      return jsonld unless uri.to_s.include?("ora.ox.ac.uk")

      make_relative_urls_absolute!(jsonld)
    end

    def self.make_relative_urls_absolute!(value)
      case value
      when Array
        value.each { |item| make_relative_urls_absolute!(item) }
      when Hash
        value.each do |key, child|
          value[key] = make_url_value_absolute(child) if key == "url"
          make_relative_urls_absolute!(value[key])
        end
      end

      value
    end

    def self.make_url_value_absolute(value)
      case value
      when String
        value.start_with?("/") && !value.start_with?("//") ? "#{ORA_BASE_URL}#{value}" : value
      when Array
        value.map { |item| make_url_value_absolute(item) }
      else
        value
      end
    end
  end
end
