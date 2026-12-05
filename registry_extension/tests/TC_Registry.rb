require 'testup/testcase'
require 'OpenSketchUp_Registry/main'

module OpenSketchUp
  module Tests
    class TC_Registry < TestUp::TestCase
      def setup
        Registry.instance_variable_set(:@providers, Hash.new { |h, k| h[k] = {} })
        Registry.instance_variable_set(:@subscribers, Hash.new { |h, k| h[k] = [] })
        Registry.instance_variable_set(:@subscriber_ids, Hash.new { |h, k| h[k] = {} })
        Registry.instance_variable_set(:@state, Hash.new { |h, k| h[k] = {} })
        Registry.instance_variable_set(:@panels, {})
        Registry.instance_variable_set(:@op_depth, Hash.new(0))
        Registry.instance_variable_set(:@event_queue, [])
      end

      # --- Service registry -------------------------------------------------

      def test_register_and_find
        callable = proc { :ok }
        result = Registry.register('test.capability', version: '1.0.0', callable: callable, description: 'Test')

        assert_equal('1.0.0', result[:version])
        assert_equal('Test', Registry.find('test.capability')[:description])
        assert(Registry.available?('test.capability'))
      end

      def test_list_is_a_copy
        Registry.register('test.capability', version: '1.0.0', callable: proc { :ok })
        Registry.list.clear

        assert(Registry.available?('test.capability'))
      end

      def test_call_forwards_arguments_keywords_and_block
        callable = proc { |value, multiplier:, &block| block.call(value * multiplier) }
        Registry.register('test.call', version: '1.0.0', callable: callable)

        assert_equal(7, Registry.call('test.call', 3, multiplier: 2) { |value| value + 1 })
      end

      def test_call_raises_for_missing_capability
        assert_raises(ArgumentError) { Registry.call('missing.capability') }
      end

      def test_same_provider_reregistration_replaces_entry
        Registry.register('test.capability', version: '1.0.0', callable: proc { :first }, provider: 'Plugin::A')
        Registry.register('test.capability', version: '2.0.0', callable: proc { :second }, provider: 'Plugin::A')

        assert_equal('2.0.0', Registry.find('test.capability')[:version])
        assert_equal(:second, Registry.call('test.capability'))
      end

      def test_multiple_providers_and_priority
        Registry.register('test.multi', version: '1.0.0', callable: proc { :low }, provider: 'Plugin::A', priority: 0)
        Registry.register('test.multi', version: '1.0.0', callable: proc { :high }, provider: 'Plugin::B', priority: 10)

        assert_equal(2, Registry.providers('test.multi').length)
        assert_equal(:high, Registry.call('test.multi'))
        assert_equal(:low, Registry.call('test.multi', provider: 'Plugin::A'))
        assert_equal(:low, Registry.find('test.multi', provider: 'Plugin::A')[:callable].call)
      end

      def test_unregister_specific_provider
        Registry.register('test.multi', version: '1.0.0', callable: proc { :a }, provider: 'Plugin::A')
        Registry.register('test.multi', version: '1.0.0', callable: proc { :b }, provider: 'Plugin::B')

        Registry.unregister('test.multi', provider: 'Plugin::A')

        assert_equal(['Plugin::B'], Registry.providers('test.multi').keys)
      end

      # --- Event bus ----------------------------------------------------------

      def test_publish_notifies_subscribers
        received = []
        Registry.subscribe('test.topic') { |payload| received << payload[:value] }

        assert_equal(1, Registry.publish('test.topic', value: 42))
        assert_equal([42], received)
      end

      def test_subscriber_error_is_isolated
        received = []
        Registry.subscribe('test.topic') { raise 'boom' }
        Registry.subscribe('test.topic') { |payload| received << payload }

        assert_equal(1, Registry.publish('test.topic', ok: true))
        assert_equal([{ ok: true }], received)
      end

      def test_unsubscribe
        received = []
        callable = Registry.subscribe('test.topic') { |payload| received << payload }
        Registry.unsubscribe('test.topic', callable)

        assert_equal(0, Registry.publish('test.topic'))
        assert_empty(received)
      end

      def test_events_queued_inside_operation_and_flushed_on_commit
        model = Sketchup.active_model
        received = []
        Registry.subscribe('test.topic') { |payload| received << payload }

        Registry.operation_enter(model)
        assert_equal(0, Registry.publish('test.topic', step: 1))
        assert_empty(received)

        Registry.operation_commit(model)
        assert_equal([{ step: 1 }], received)
      end

      def test_events_dropped_when_operation_aborts
        model = Sketchup.active_model
        received = []
        Registry.subscribe('test.topic') { |payload| received << payload }

        Registry.operation_enter(model)
        Registry.publish('test.topic', step: 1)
        Registry.operation_abort(model)

        assert_empty(received)
      end

      def test_nested_operation_flushes_only_after_outermost_commit
        model = Sketchup.active_model
        received = []
        Registry.subscribe('test.topic') { |payload| received << payload }

        Registry.operation_enter(model)
        Registry.operation_enter(model)
        Registry.publish('test.topic')
        Registry.operation_leave(model)
        assert_empty(received)

        Registry.operation_commit(model)
        assert_equal(1, received.length)
      end

      # --- Shared state -------------------------------------------------------

      def test_state_round_trip_per_namespace
        Registry.state_set('Plugin::A', 'count', 5)
        Registry.state_set('Plugin::B', 'count', 9)

        assert_equal(5, Registry.state_get('Plugin::A', 'count'))
        assert_equal(9, Registry.state_get('Plugin::B', 'count'))
        assert_equal(0, Registry.state_get('Plugin::A', 'missing', default: 0))
        assert_equal({ 'count' => 5 }, Registry.state_slice('Plugin::A'))

        Registry.state_delete('Plugin::A', 'count')
        assert_nil(Registry.state_get('Plugin::A', 'count'))
        assert_equal(['Plugin::B'], Registry.state_namespaces)
      end

      # --- Panels ---------------------------------------------------------------

      def test_register_and_unregister_panel
        Registry.register_panel('test.panel', title: 'Test', html: '<p>Hi</p>', provider: 'Plugin::A')

        assert_equal('Test', Registry.panels['test.panel'][:title])
        Registry.unregister_panel('test.panel')
        assert_empty(Registry.panels)
      end

      def test_panel_dispatch_routes_to_handler
        Registry.register_panel('test.panel', title: 'T', html: '<p>x</p>',
                                handler: proc { |payload| "<p>got #{payload['cmd']}</p>" })

        assert_equal('<p>got go</p>', Registry.panel_dispatch('test.panel', { 'cmd' => 'go' }))
        assert_nil(Registry.panel_dispatch('missing.panel', {}))

        Registry.register_panel('quiet.panel', title: 'Q', html: '<p>q</p>')
        assert_nil(Registry.panel_dispatch('quiet.panel', {}))   # no handler registered
      end

      def test_panel_dispatch_isolates_handler_errors
        Registry.register_panel('bad.panel', title: 'B', html: '<p>b</p>',
                                handler: proc { raise 'boom' })

        assert_nil(Registry.panel_dispatch('bad.panel', {}))
      end

      # --- Introspection ---------------------------------------------------------

      def test_describe_omits_callable
        Registry.register('test.cap', version: '1.0.0', provider: 'Plugin::A',
                          parameters: { x: 'Float' }, description: 'Desc',
                          callable: proc { :ok })

        info = Registry.describe('test.cap')
        assert_equal('Plugin::A', info[:provider])
        assert_equal({ x: 'Float' }, info[:parameters])
        refute(info.key?(:callable))
      end

      def test_catalog_snapshot
        Registry.register('test.cap', version: '1.0.0', provider: 'Plugin::A', callable: proc {})
        Registry.subscribe('test.topic') {}
        Registry.state_set('Plugin::A', 'k', 1)
        Registry.register_panel('p', title: 'P', html: 'x', handler: proc {})

        cat = Registry.catalog
        assert_equal(['Plugin::A'], cat[:capabilities]['test.cap'].map { |e| e[:provider] })
        assert_includes(cat[:topics], 'test.topic')
        assert_includes(cat[:state_namespaces], 'Plugin::A')
        assert_equal('p', cat[:panels].first[:id])
        refute(cat[:panels].first.key?(:handler))
      end

      def test_no_ghost_keys_for_missing_or_unregistered_capabilities
        refute(Registry.available?('ghost.cap'))
        assert_nil(Registry.find('ghost.cap'))
        assert_empty(Registry.providers('ghost.cap'))
        assert_empty(Registry.list)
        assert_empty(Registry.catalog[:capabilities])

        Registry.register('temp.cap', version: '1.0.0', provider: 'Plugin::A', callable: proc {})
        Registry.unregister('temp.cap', provider: 'Plugin::A')
        assert_empty(Registry.list)
        assert_empty(Registry.catalog[:capabilities])
      end

      def test_no_ghost_topics_on_publish_or_unsubscribe
        assert_equal(0, Registry.publish('nobody.listening', value: 1))
        assert_empty(Registry.catalog[:topics])

        cb = Registry.subscribe('temp.topic') {}
        Registry.unsubscribe('temp.topic', cb)
        assert_empty(Registry.catalog[:topics])
      end

      def test_hub_html_escapes_closing_script_tag
        require 'json'
        html = Registry.send(:hub_html, [{ id: 'p', title: '</script><img src=x>' }])
        refute_includes(html, '</script><img')
        assert_includes(html, '<\/script><img')
      end

      def test_subscribe_with_id_replaces_previous_listener
        Registry.instance_variable_set(:@subscriber_ids, Hash.new { |h, k| h[k] = {} })
        hits = []
        Registry.subscribe('reload.topic', id: 'Plugin::A') { hits << :first }
        Registry.subscribe('reload.topic', id: 'Plugin::A') { hits << :second }

        assert_equal(1, Registry.publish('reload.topic'))
        assert_equal([:second], hits)

        Registry.unsubscribe('reload.topic', id: 'Plugin::A')
        assert_equal(0, Registry.publish('reload.topic'))
        assert_empty(Registry.catalog[:topics])
      end

      def test_bus_explorer_html_lists_and_escapes_capabilities
        Registry.register('query.test', version: '1.0.0', provider: 'A<B>',
                                        parameters: { x: 'Float' }, callable: proc {})
        html = Registry.send(:bus_explorer_html)
        assert_includes(html, 'query.test')
        assert_includes(html, 'A&lt;B&gt;')
        assert_includes(html, 'Copy Catalog JSON')
      end
    end
  end
end
