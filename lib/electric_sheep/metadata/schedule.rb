require 'fugit'

module ElectricSheep
  module Metadata
    module Schedule
      class Base < Metadata::Base
        attr_reader :scheduled_at

        def initialize(*args)
          super
          update!
        end

        def expired?
          Time.now >= scheduled_at
        end

        def update!; end
      end

      class Hourly < Base
        option :past

        def update!
          @scheduled_at = Time.now.at_beginning_of_hour.in(1.hour)
          return unless option(:past)
          @scheduled_at = @scheduled_at.in(option(:past).to_i.minutes)
        end
      end

      class Timed < Base
        option :at

        protected

        def at_time(time)
          at = (option(:at) || '').split(':')
          time.change(hour: at[0].to_i, min: at[1].to_i, sec: 0)
        end
      end

      class Daily < Timed
        def update!
          @scheduled_at = at_time(Time.now)
          @scheduled_at = @scheduled_at.in(1.day) if @scheduled_at < Time.now
        end
      end

      class Weekly < Timed
        option :on, required: true

        DAYS = %w(sunday monday tuesday wednesday thursday friday saturday)
               .freeze

        def update!
          bow = Time.now.at_beginning_of_week(:sunday)
          @scheduled_at = at_time(bow).in(day_index.days)
          @scheduled_at = @scheduled_at.in(1.week) if @scheduled_at < Time.now
        end

        private

        def day_index
          DAYS.find_index(option(:on).to_s.downcase) ||
            raise(SheepException, "Invalid day \"#{option(:on)}\" for weekly " \
                                  "schedule, expected one of #{DAYS.join(', ')}")
        end
      end

      class Monthly < Timed
        option :every

        def days_in_month(time)
          Time.days_in_month(time.month, time.year)
        end

        def update!
          day = option(:every) || 1
          basetime = at_time(Time.now)
          @scheduled_at = adjust(basetime, day)
          return unless @scheduled_at < Time.now
          @scheduled_at = adjust(basetime.in(1.month), day)
        end

        protected

        def adjust(time, day)
          time.change(day: [day.to_i, days_in_month(time)].min)
        end
      end

      class Cron < Base
        option :expression, required: true

        def update!
          @parser ||= parse_expression
          @scheduled_at = @parser.next_time(Time.now).to_t
        end

        private

        def parse_expression
          Fugit::Cron.parse(expression) ||
            raise(SheepException, "Invalid cron expression \"#{expression}\"")
        end
      end
    end
  end
end
