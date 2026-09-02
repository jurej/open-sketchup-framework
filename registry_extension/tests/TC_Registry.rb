require 'testup/testcase'
require 'OpenSketchUp_Registry/main'

module OpenSketchUp
  module Tests
    class TC_Registry < TestUp::TestCase
      def setup
        Registry.instance_variable_set(:@registry, {})
      end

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

      def test_later_registration_replaces_existing_capability
        Registry.register('test.capability', version: '1.0.0', callable: proc { :first })
        Registry.register('test.capability', version: '2.0.0', callable: proc { :second })

        assert_equal('2.0.0', Registry.find('test.capability')[:version])
        assert_equal(:second, Registry.call('test.capability'))
      end
    end
  end
end
