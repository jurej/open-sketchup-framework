module OpenSketchUp
  module Registry
    VERSION = '0.2.1'.freeze
    @registry = {}

    def self.register(capability_id, version:, callable:, description: '')
      @registry[capability_id.to_s] = {
        version: version,
        description: description,
        callable: callable,
        registered_at: Time.now
      }
    end

    def self.find(capability_id)
      @registry[capability_id.to_s]
    end

    def self.list
      @registry.dup
    end

    def self.available?(capability_id)
      !find(capability_id).nil?
    end

    def self.call(capability_id, *args, **kwargs, &block)
      capability = find(capability_id)
      raise ArgumentError, "OpenSketchUp::Registry: Capability '#{capability_id}' not found." unless capability

      if kwargs.empty?
        capability[:callable].call(*args, &block)
      else
        capability[:callable].call(*args, **kwargs, &block)
      end
    end
  end
end
