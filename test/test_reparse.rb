# frozen_string_literal: true

require 'minitest/autorun'
require 'open3'
require 'rbconfig'
require 'tmpdir'

$LOAD_PATH.unshift(File.expand_path('../lib', __dir__))
require 'ridl/runner'
require 'ridl/require'
require 'idl3toidl2'

# The generated IDL must be valid IDL that RIDL parses again, and it must not
# contain any IDL3 construct.
class ReparseTest < Minitest::Test
  IDL3_NODES = [IDL::AST::Component, IDL::AST::Home, IDL::AST::Eventtype,
                IDL::AST::Connector, IDL::AST::Porttype, IDL::AST::Port].freeze

  Dir[File.expand_path('fixtures/**/*.idl', __dir__)].sort.each do |input|
    name = File.basename(input, '.idl').gsub(/\W/, '_')
    define_method("test_#{name}_reparses_as_idl2") do
      Dir.mktmpdir do |dir|
        output = File.join(dir, File.basename(input))
        script = File.expand_path('../script/idl3toidl2.rb', __dir__)
        _out, err, status = Open3.capture3(RbConfig.ruby, script, input, output)
        assert status.success?, err

        root = parse(output)
        remaining = idl3_nodes(root)
        assert_empty remaining, "IDL3 constructs left in #{File.basename(input)}: #{remaining.join(', ')}"
      end
    end
  end

  def test_component_maps_to_ccmobject_interface
    root = parse_converted('idl3_entities.idl')
    worker = root.resolve('Worker')
    assert_kind_of IDL::AST::Interface, worker
    assert_equal ['Components::CCMObject', 'Control'], worker.bases.map(&:scoped_name)
    operations = worker.operations.map { |op| op.name.to_s }
    %w[provide_endpoint connect_peers disconnect_peers get_connections_peers
       connect_event_source disconnect_event_source subscribe_event_stream
       unsubscribe_event_stream get_consumer_event_sink].each do |op|
      assert_includes operations, op
    end
  end

  def test_porttype_multiplex_receptacle_stays_multiplex
    worker = parse_converted('idl3_entities.idl').resolve('Worker')
    op = worker.operations.find { |o| o.name.to_s == 'connect_port_group_observers' }
    assert_equal 'Components::Cookie', op.idltype.node.scoped_name
  end

  def test_home_maps_to_explicit_implicit_and_equivalent_interface
    root = parse_converted('idl3_entities.idl')
    home = root.resolve('WorkerHome')
    assert_equal %w[WorkerHomeExplicit WorkerHomeImplicit], home.bases.map(&:scoped_name)
    implicit = root.resolve('WorkerHomeImplicit')
    assert_equal %w[create find_by_primary_key remove get_primary_key], implicit.operations.map { |op| op.name.to_s }
  end

  def test_eventtype_maps_to_valuetype_and_consumer
    root = parse_converted('ccm_events.idl')
    events = root.resolve('Events')
    tick = events.resolve('Tick')
    assert_instance_of IDL::AST::Valuetype, tick
    assert_equal ['Components::EventBase'], tick.bases.map(&:scoped_name)
    assert_equal ['Events::Tick'], events.resolve('Alarm').bases.map(&:scoped_name)
    assert_equal ['Events::TickConsumer'], events.resolve('AlarmConsumer').bases.map(&:scoped_name)
    # CORBA 3.4 Part 3, 6.7.1.1: void push_B (in B the_b);
    push = events.resolve('AlarmConsumer').operations.first
    assert_equal 'push_Alarm', push.name.to_s
    assert_equal 'the_alarm', push.params.first.name.to_s
  end

  private

  def parse_converted(fixture)
    input = File.expand_path("fixtures/#{fixture}", __dir__)
    Dir.mktmpdir do |dir|
      output = File.join(dir, fixture)
      script = File.expand_path('../script/idl3toidl2.rb', __dir__)
      _out, err, status = Open3.capture3(RbConfig.ruby, script, input, output)
      assert status.success?, err
      parse(output)
    end
  end

  def parse(file)
    parser = IDL::Parser.new(idlversion: 4, ignore_pidl: true,
                             includepaths: [File.join(File.dirname(file), ''),
                                            File.join(File.expand_path('support', __dir__), '')])
    File.open(file) { |io| parser.parse(io) }
    parser.instance_variable_get(:@d).root
  end

  def idl3_nodes(node, found = [])
    node.select_members { true }.each do |child|
      found << "#{child.class.name.split('::').last} #{child.scoped_name}" if IDL3_NODES.any? { |k| child.is_a?(k) }
      idl3_nodes(child, found) if child.is_a?(IDL::AST::Node)
    end
    found
  end
end
