module FAIRChampionHarvester
  class Config
    def self.load!
      config = ParseConfig.new(File.dirname(__FILE__) + "/config.conf")

      extruct_command = "extruct"
      if config["extruct"] && config["extruct"]["command"] && !config["extruct"]["command"].empty?
        extruct_command = config["extruct"]["command"]
      end
      extruct_command.strip!

      set_utils_constant(:ExtructCommand, extruct_command)

      rdf_command = "rdf"
      if config["rdf"] && config["rdf"]["command"] && !config["rdf"]["command"].empty?
        rdf_command = config["rdf"]["command"]
      end
      rdf_command.strip!
      validate_rdf_command!(rdf_command)
      set_utils_constant(:RDFCommand, rdf_command)

      tika_command = "http://localhost:9998/meta"
      if config["tika"] && config["tika"]["command"] && !config["tika"]["command"].empty?
        tika_command = config["tika"]["command"]
      end
      set_utils_constant(:TikaCommand, tika_command)
    end

    def self.validate_rdf_command!(rdf_command)
      if rdf_command.match?(/echo/i)
        abort "The RDF command in the config file appears to be subject to command injection.  I will not continue"
      end

      unless rdf_command.end_with?("rdf")
        abort "this software requires that Kelloggs Distiller tool is used. The distiller command must end in 'rdf'"
      end
    end

    def self.set_utils_constant(name, value)
      FAIRChampionHarvester::Utils.send(:remove_const, name) if FAIRChampionHarvester::Utils.const_defined?(name, false)
      FAIRChampionHarvester::Utils.const_set(name, value)
    end

    load!
  end
end
