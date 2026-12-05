require 'spec_helper'

describe ElectricSheep::Retention do
  def entry(stamp, base = 'db', ext = '.tar.gz')
    name = "#{base}-#{stamp}#{ext}"
    [name, ElectricSheep::Retention.parse_time(name, base, ext)]
  end

  def deletions(keep, stamps, always = [])
    entries = stamps.map { |s| entry(s) }
    ElectricSheep::Retention::Policy.new(keep)
                                    .select_deletions(entries, always)
                                    .map { |n| n[3, 15] }
  end

  describe 'validating the option' do
    def errors(keep)
      ElectricSheep::Retention.errors_for(keep)
    end

    it 'accepts nil, positive integers and known keys' do
      errors(nil).must_equal []
      errors(3).must_equal []
      errors(last: 1, daily: 2, weekly: 3, monthly: 4).must_equal []
    end

    it 'rejects zero, negative and non integers' do
      [0, -1, { last: 0 }, { daily: '3' }, { weekly: 1.5 }].each do |keep|
        errors(keep).wont_be_empty
      end
    end

    it 'rejects unknown keys, empty hashes and other types' do
      errors(yearly: 1).first.must_match(/Unknown keep rule/)
      errors({}).wont_be_empty
      errors('3').wont_be_empty
      errors([1]).wont_be_empty
    end

    it 'refuses to build an invalid policy' do
      proc { ElectricSheep::Retention::Policy.new(0) }
        .must_raise ArgumentError
    end
  end

  describe 'parsing names' do
    it 'matches the same basename and extension only' do
      parse = ->(n) { ElectricSheep::Retention.parse_time(n, 'db', '.tar.gz') }
      parse.call('db-20240105-101112.tar.gz')
           .must_equal Time.utc(2024, 1, 5, 10, 11, 12)
      ['xdb-20240105-101112.tar.gz', 'db-20240105-101112.tar',
       'db-20240105-101112.tar.gz.bak', 'db-20240105-101112xtar.gz',
       'db-2024010-101112.tar.gz', 'db-20240230-101112.tar.gz',
       'db-20240105-251112.tar.gz', 'db.tar.gz'].each do |name|
        parse.call(name).must_be_nil
      end
    end

    it 'escapes the basename and extension' do
      ElectricSheep::Retention
        .parse_time('a+b-20240105-101112.x', 'a+b', '.x').wont_be_nil
      ElectricSheep::Retention
        .parse_time('aab-20240105-101112.x', 'a+b', '.x').must_be_nil
      ElectricSheep::Retention
        .parse_time('a-20240105-101112xx', 'a', '.x').must_be_nil
    end

    it 'supports a missing extension' do
      ElectricSheep::Retention
        .parse_time('d-20240105-101112', 'd', nil).wont_be_nil
    end

    it 'selects siblings' do
      names = ['db-20240105-101112.tar', 'junk', 'db-x.tar']
      ElectricSheep::Retention.siblings(names, 'db', '.tar').map(&:first)
                              .must_equal ['db-20240105-101112.tar']
    end
  end

  describe ElectricSheep::Retention::Policy do
    it 'deletes nothing from an empty list' do
      deletions(3, []).must_equal []
    end

    it 'keeps the last n (shorthand)' do
      stamps = %w[20240101-000000 20240102-000000 20240103-000000
                  20240104-000000]
      deletions(2, stamps).must_equal %w[20240101-000000 20240102-000000]
      deletions({ last: 2 }, stamps.reverse)
        .must_equal %w[20240101-000000 20240102-000000]
    end

    it 'keeps everything when fewer than n' do
      deletions(5, %w[20240101-000000]).must_equal []
    end

    it 'always keeps the protected name' do
      stamps = %w[20240101-000000 20240102-000000 20240103-000000]
      deletions(1, stamps, ['db-20240101-000000.tar.gz'])
        .must_equal %w[20240102-000000]
    end

    it 'keeps the newest backup of each of the last n days' do
      stamps = %w[20240103-010000 20240103-230000 20240102-120000
                  20240102-130000 20240101-000000]
      deletions({ daily: 2 }, stamps)
        .must_equal %w[20240101-000000 20240102-120000 20240103-010000]
    end

    it 'counts distinct days, not elapsed days' do
      stamps = %w[20240101-000000 20240110-000000 20240120-000000]
      deletions({ daily: 2 }, stamps).must_equal %w[20240101-000000]
    end

    it 'distinguishes the same day of different years and months' do
      stamps = %w[20230105-000000 20231205-000000 20240105-000000]
      deletions({ daily: 3 }, stamps).must_equal []
      deletions({ daily: 1 }, stamps)
        .must_equal %w[20230105-000000 20231205-000000]
    end

    it 'keeps the newest backup of each ISO week' do
      # Mon 2024-01-01 and Sun 2024-01-07 belong to week 1, 01-08 to week 2
      stamps = %w[20240101-000000 20240107-000000 20240108-000000]
      deletions({ weekly: 1 }, stamps)
        .must_equal %w[20240101-000000 20240107-000000]
      deletions({ weekly: 2 }, stamps).must_equal %w[20240101-000000]
    end

    it 'handles weeks across years' do
      # 2020-12-31 and 2021-01-03 are both in ISO week 53 of 2020;
      # 2021-01-04 starts week 1 of 2021. 2019-12-30 is week 1 of 2020.
      stamps = %w[20191230-000000 20201231-000000 20210103-000000
                  20210104-000000]
      deletions({ weekly: 2 }, stamps)
        .must_equal %w[20191230-000000 20201231-000000]
      deletions({ weekly: 3 }, stamps).must_equal %w[20201231-000000]
      deletions({ weekly: 4 }, stamps).must_equal %w[20201231-000000]
    end

    it 'keeps the newest backup of each month' do
      stamps = %w[20240101-000000 20240131-235959 20240201-000000
                  20240301-000000]
      deletions({ monthly: 2 }, stamps)
        .must_equal %w[20240101-000000 20240131-235959]
    end

    it 'keeps the union of the rules' do
      stamps = %w[20240101-000000 20240215-000000 20240301-000000
                  20240302-000000 20240303-000000]
      deletions({ last: 1, daily: 2, monthly: 3 }, stamps)
        .must_equal %w[20240301-000000]
      deletions({ last: 1, daily: 1 }, stamps)
        .must_equal %w[20240101-000000 20240215-000000 20240301-000000
                       20240302-000000]
      deletions({ last: 2, monthly: 1 }, stamps)
        .must_equal %w[20240101-000000 20240215-000000 20240301-000000]
    end

    it 'accepts string keys and does not depend on input order' do
      stamps = %w[20240103-000000 20240101-000000 20240102-000000]
      deletions({ 'last' => 1 }, stamps)
        .must_equal %w[20240101-000000 20240102-000000]
    end
  end
end
