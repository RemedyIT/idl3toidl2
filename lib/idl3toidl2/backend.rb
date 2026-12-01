# frozen_string_literal: true

module IDL
  module Idl3toidl2
    TITLE = 'RIDL IDL3-to-IDL2 backend'.freeze
    COPYRIGHT = 'Copyright (c) 2026'.freeze

    module ScannerMixin
      def chk_identifier(identifier)
        identifier
      end
    end

    Scanner.include(ScannerMixin)

    Backend.configure('idl3toidl2', File.expand_path('../ridlbe/idl3toidl2', __dir__),
                      TITLE, COPYRIGHT, VERSION) do |becfg|
      becfg.on_setup do |optlist, ridl_params|
        ridl_params[:include_suffix] = nil
        ridl_params[:components_include] = 'Components.idl'

        # extended options in the usual RIDL backend style: -Wb,key=value
        optlist.for_switch '-W<extended option>=OPT', type: String, separator: true do |swcfg|
          swcfg.for_group :b_extopt do |grpcfg|
            grpcfg.on_prepare do |arg, _params|
              if /^b,(.*)=(.*)/ =~ arg
                return [::Regexp.last_match(1), ::Regexp.last_match(2)]
              end

              nil
            end
            grpcfg.for_params :strings,
              params: {
                'include_suffix' => { description: "-Wb,include_suffix=SUFFIX\tRewrite #include \"x.idl\" into \"x<SUFFIX>.idl\"" },
                'components_include' => { description: "-Wb,components_include=FILE\tInclude written for CCM constructs (default Components.idl)" }
              }
          end
        end
        optlist.for_switch '--no-components-include',
                           description: ['Do not write an include for Components.idl.'] do |swcfg|
          swcfg.on_exec do |_arg, params|
            params[:components_include] = nil
          end
        end
      end

      becfg.on_process_input do |parser, options|
        output = options[:output] ? File.open(options[:output], 'w') : $stdout
        begin
          parser.visit_nodes(
            ::IDL::Idl3toidl2::Idl2Writer.new(output,
                                              source_name: options[:idlfile],
                                              include_suffix: options[:include_suffix],
                                              components_include: options[:components_include])
          )
        ensure
          output.close if options[:output] && !output.closed?
        end
      end
    end
  end
end
