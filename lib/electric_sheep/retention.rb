module ElectricSheep
  # Grandfather-father-son retention of timestamped artifacts.
  module Retention
    RULES = %i[last daily weekly monthly].freeze
    TIMESTAMP = '(\d{8})-(\d{6})'.freeze

    class << self
      # Normalizes the keep option: an Integer is a shorthand for
      # { last: n }. Returns a Hash with symbol keys.
      def normalize(keep)
        return { last: keep } if keep.is_a?(Integer)
        return {} unless keep.respond_to?(:to_h)

        keep.to_h.transform_keys { |k| k.respond_to?(:to_sym) ? k.to_sym : k }
      end

      # Returns an array of error messages, empty if the option is valid.
      def errors_for(keep)
        return [] if keep.nil?
        unless keep.is_a?(Integer) || keep.is_a?(Hash)
          return ['Option keep must be a positive integer or a hash ' \
                  "with the keys #{RULES.join(', ')}"]
        end
        rules = normalize(keep)
        return ['Option keep must not be empty'] if rules.empty?

        rules.flat_map { |rule, count| rule_errors(rule, count) }
      end

      # Parses the time out of an artifact name, nil unless the name is
      # "<basename>-YYYYMMDD-HHMMSS<extension>".
      def parse_time(name, basename, extension)
        match = pattern(basename, extension).match(name)
        return unless match

        build_time(match[1], match[2])
      end

      # The [name, time] pairs of the names which are siblings of the
      # artifact (same basename and extension, timestamped).
      def siblings(names, basename, extension)
        names.filter_map do |name|
          time = parse_time(name, basename, extension)
          [name, time] if time
        end
      end

      private

      def build_time(date, time)
        parts = [date[0, 4], date[4, 2], date[6, 2],
                 time[0, 2], time[2, 2], time[4, 2]].map(&:to_i)
        Time.utc(*parts).tap do |result|
          # Reject overflowing values (e.g. February 30th)
          return nil unless result.day == parts[2]
        end
      rescue ArgumentError
        nil
      end

      def pattern(basename, extension)
        Regexp.new("\\A#{Regexp.escape(basename.to_s)}-#{TIMESTAMP}" \
                   "#{Regexp.escape(extension.to_s)}\\z")
      end

      def rule_errors(rule, count)
        unless RULES.include?(rule)
          return ["Unknown keep rule \"#{rule}\", " \
                  "expected one of: #{RULES.join(', ')}"]
        end
        return [] if count.is_a?(Integer) && count.positive?

        ["Keep rule \"#{rule}\" must be a positive integer, got #{count.inspect}"]
      end
    end

    # Selects the artifacts to delete. Pure: works on names and times only.
    class Policy
      BUCKETS = {
        daily: ->(t) { [t.year, t.yday] },
        weekly: ->(t) { [t.to_date.cwyear, t.to_date.cweek] },
        monthly: ->(t) { [t.year, t.month] }
      }.freeze

      def initialize(keep)
        errors = Retention.errors_for(keep)
        raise ArgumentError, errors.first if errors.any?

        @rules = Retention.normalize(keep)
      end

      # entries: array of [name, time]; always_keep: names which must be
      # kept whatever the rules say. Returns the names to delete, oldest
      # first.
      def select_deletions(entries, always_keep = [])
        sorted = entries.sort_by { |name, time| [time, name] }.reverse
        kept = kept_names(sorted) + Array(always_keep)
        sorted.map(&:first).reject { |name| kept.include?(name) }.reverse
      end

      private

      def kept_names(sorted)
        kept = sorted.first(@rules.fetch(:last, 0)).map(&:first)
        BUCKETS.each_key do |rule|
          kept.concat(bucket(sorted, rule))
        end
        kept
      end

      # The newest entry of each of the n most recent distinct buckets
      def bucket(sorted, rule)
        count = @rules[rule]
        return [] unless count

        sorted.uniq { |_, time| BUCKETS.fetch(rule).call(time) }.first(count).map(&:first)
      end
    end
  end
end
