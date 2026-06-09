# frozen_string_literal: true

module ActiveRecord
  class AssociationRelation < Relation # :nodoc:
    def initialize(klass, association, **)
      super(klass)
      @association = association
    end

    def proxy_association
      @association
    end

    def ==(other)
      other == records
    end

    %w(insert insert_all insert! insert_all! upsert upsert_all).each do |method|
      class_eval <<~RUBY, __FILE__, __LINE__ + 1
        def #{method}(...)
          if @association.reflection.through_reflection?
            raise ArgumentError, "Bulk insert or upsert is currently not supported for has_many through association"
          end

          super
        end
      RUBY
    end

    private
      def bypasses_loaded_collection_association?
        ActiveRecord.warn_on_bypassed_preloaded_association &&
          @association.reflection.collection? &&
          @association.loaded? &&
          values_for_queries.any?
      end

      def warn_on_bypassed_preloaded_association
        name = "bypassed_preloaded_association.active_record"
        ActiveSupport::Notifications.instrument(name, owner: @association.owner.class, reflection: @association.reflection)
      end

      def _new(attributes, &block)
        @association.build(attributes, &block)
      end

      def _create(attributes, &block)
        @association.create(attributes, &block)
      end

      def _create!(attributes, &block)
        @association.create!(attributes, &block)
      end

      def exec_queries
        warn_on_bypassed_preloaded_association if bypasses_loaded_collection_association?

        super do |record|
          @association.set_inverse_instance_from_queries(record)
          @association.set_strict_loading(record)
          yield record if block_given?
        end
      end
  end
end
