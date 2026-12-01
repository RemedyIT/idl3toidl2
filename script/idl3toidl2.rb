#!/usr/bin/env ruby
# frozen_string_literal: true

require 'optparse'

options = { includepaths: [] }
args = OptionParser.new do |opts|
  opts.banner = "Usage: #{$PROGRAM_NAME} [options] INPUT.idl [OUTPUT.idl]"
  opts.on('-I DIR', 'Add include search path') { |dir| options[:includepaths] << File.join(dir, '') }
  opts.on('--include-suffix=SUFFIX', 'Rewrite #include "x.idl" into "x<SUFFIX>.idl"') do |suffix|
    options[:include_suffix] = suffix
  end
  opts.on('--no-components-include', 'Do not write an include for Components.idl') do
    options[:components_include] = nil
  end
end.parse(ARGV)

unless (1..2).cover?(args.length)
  warn "Usage: #{$PROGRAM_NAME} [options] INPUT.idl [OUTPUT.idl]"
  exit 2
end

$LOAD_PATH.unshift(File.expand_path('../lib', __dir__))

require 'ridl/runner'
require 'ridl/require'
require 'idl3toidl2'

input_path, output_path = args
parser = IDL::Parser.new(idlversion: 4, ignore_pidl: true,
                         includepaths: [File.join(File.dirname(input_path), '')] + options[:includepaths])
File.open(input_path) { |io| parser.parse(io) }

writer_options = { source_name: input_path, include_suffix: options[:include_suffix] }
writer_options[:components_include] = options[:components_include] if options.key?(:components_include)
output = output_path ? File.open(output_path, 'w') : $stdout
begin
  parser.visit_nodes(IDL::Idl3toidl2::Idl2Writer.new(output, writer_options))
ensure
  output.close if output_path && !output.closed?
end
