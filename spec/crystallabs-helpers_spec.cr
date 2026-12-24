require "./spec_helper"
require "file_utils"

# A flags enum used to exercise the Enums helpers.
@[Flags]
enum SpecColor
  Red
  Green
  Blue
end

private class BooleanHolder
  include Crystallabs::Helpers::Boolean
end

private class WidgetWithEnum
  Crystallabs::Helpers::Enums.enum_property color : SpecColor = SpecColor::Red

  def initialize(color : SpecColor | Crystallabs::Helpers::Enums::Shorthands = @color)
    self.color = color
  end
end

private class Loggy
  include Crystallabs::Helpers::Logging

  def describe_it(a, b)
    my a, b
  end

  # Exercises macro hygiene: a caller-local variable literally named `__s`
  # must not collide with (or be clobbered by) the builder the `my` macro uses.
  def describe_with_local_s(a)
    __s = "caller"
    result = my a
    {result, __s}
  end
end

private class Person
  include Crystallabs::Helpers::Alias_Methods

  getter name : String

  def initialize(@name : String)
  end

  alias_method full_name, name

  def greeting
    "hi #{name}"
  end

  alias_previous hello
end

private class Gadget
  include Crystallabs::Helpers::Alias_Methods

  property level : Int32 = 0

  # Aliasing a setter: the forwarder reproduces the setter's parameter list
  # verbatim and must compile and forward the assigned value.
  alias_method :set_level=, :level=
end

private class Bag
  include Crystallabs::Helpers::Alias_Methods

  @items = Hash(String, Int32).new

  def [](key)
    @items[key]
  end

  def []=(key, value)
    @items[key] = value
  end

  # The index setter `[]=` takes two arguments (index + value); copying its
  # parameter list verbatim must compile and forward both.
  alias_method :store, :[]=
end

private class Knob
  include Crystallabs::Helpers::Alias_Methods

  property level : Int32 = 0

  def assign(v)
    @level = v
  end

  # Aliasing a setter-named alias (`position=`) onto a regular method: the
  # forwarder built from the method's verbatim parameters must still compile
  # and forward correctly.
  alias_method :position=, :assign
end

private class Walker
  include Crystallabs::Helpers::Alias_Methods

  # Yields without declaring a block parameter: the alias must still accept a
  # block, and pass the yielded values through with their arity intact.
  def each_pair(&)
    yield 1, "a"
    yield 2, "b"
  end

  alias_method :pairs, :each_pair
end

private class WidgetWithNilableEnum
  Crystallabs::Helpers::Enums.enum_property color : SpecColor? = nil
end

private class Signatures
  include Crystallabs::Helpers::Alias_Methods

  def external(in x : Int32, to y = x, *, with z = 0)
    {x, y, z}
  end

  alias_method :external_alias, :external

  def generic(x : T, y : Array(U)) forall T, U
    {T, U}
  end

  alias_method :generic_alias, :generic

  def options(**opts : Int32)
    :int
  end

  def options(**opts : String)
    :string
  end

  alias_method :options_alias, :options

  def typed_block(& : Int32, Int32 -> Int32)
    yield 1, 2
  end

  alias_method :typed_block_alias, :typed_block

  def empty_block(& : -> Int32)
    yield
  end

  alias_method :empty_block_alias, :empty_block
end

describe Crystallabs::Helpers do
  describe Crystallabs::Helpers::Logging do
    it "renders the method name and inspected arguments" do
      Loggy.new.describe_it(1, "x").should eq %(describe_it: a=1 b="x")
    end

    it "does not collide with a caller-local variable named __s" do
      result, s = Loggy.new.describe_with_local_s(1)
      result.should eq %(describe_with_local_s: a=1)
      # The caller's own `__s` is left untouched by the macro expansion.
      s.should eq "caller"
    end
  end

  describe Crystallabs::Helpers::Boolean do
    it "accepts a non-Bool `empty` value for strings" do
      b = BooleanHolder.new
      b.to_b(" ", nil).should be_nil
      b.to_b(" no ", nil).should be_false
      b.to_b("yes", nil).should be_true
    end

    b = BooleanHolder.new

    it "converts strings" do
      b.to_b("1").should be_true
      b.to_b("true").should be_true
      b.to_b("yes").should be_true
      b.to_b("0").should be_false
      b.to_b("-0").should be_false
      b.to_b("0n").should be_false
      b.to_b("false").should be_false
      b.to_b("no").should be_false
      b.to_b("off").should be_false
      b.to_b("f").should be_false
      b.to_b("n").should be_false
      b.to_b(" ").should be_false
      b.to_b("").should be_false
    end

    it "treats falsy tokens case-insensitively" do
      b.to_b("False").should be_false
      b.to_b("FALSE").should be_false
      b.to_b("FaLsE").should be_false
      b.to_b("0N").should be_false
      # non-falsy strings remain true regardless of case
      b.to_b("True").should be_true
    end

    it "recognizes falsy tokens despite surrounding whitespace" do
      # Common when values come from env vars, files or CLI args with a trailing newline.
      b.to_b("0\n").should be_false
      b.to_b(" 0 ").should be_false
      b.to_b("false\n").should be_false
      b.to_b("  FALSE  ").should be_false
      # A truthy token wrapped in whitespace stays truthy.
      b.to_b(" true \n").should be_true
    end

    it "honors the empty fallback for blank strings" do
      b.to_b("", empty: true).should be_true
      b.to_b("", empty: false).should be_false
    end

    it "treats whitespace-only strings as blank, honoring the empty fallback" do
      b.to_b("   ").should be_false
      b.to_b("\t").should be_false
      b.to_b(" ", empty: true).should be_true
    end

    it "converts integers" do
      b.to_b(0).should be_false
      b.to_b(1).should be_true
      b.to_b(-5).should be_true
    end

    it "converts chars" do
      b.to_b('0').should be_false
      b.to_b('f').should be_false
      b.to_b('n').should be_false
      b.to_b('F').should be_false
      b.to_b('N').should be_false
      b.to_b('1').should be_true
      b.to_b('y').should be_true
    end

    it "forwards the empty fallback for blank (whitespace) chars" do
      b.to_b(' ', empty: true).should be_true
      b.to_b(' ', empty: false).should be_false
    end

    it "converts nil and bools" do
      b.to_b(nil).should be_false
      b.to_b(true).should be_true
      b.to_b(false).should be_false
    end

    it "accepts the empty keyword uniformly across overloads (incl. Bool)" do
      b.to_b(true, empty: true).should be_true
      b.to_b(false, empty: true).should be_false
    end

    it "honors the empty fallback for nil (the canonical blank value)" do
      b.to_b(nil, empty: true).should be_true
      b.to_b(nil, empty: false).should be_false
    end

    it "converts bools to ints" do
      b.to_i(true).should eq 1
      b.to_i(false).should eq 0
    end
  end

  describe Crystallabs::Helpers::Enums do
    it "accepts shorthands and nil for a nilable enum_property" do
      w = WidgetWithNilableEnum.new
      w.color = :green
      w.color.should eq SpecColor::Green
      w.color = {:red, "blue"}
      w.color.should eq(SpecColor::Red | SpecColor::Blue)
      w.color = nil
      w.color.should be_nil
    end

    it "passes through a value already of the enum type" do
      Crystallabs::Helpers::Enums.from(SpecColor, SpecColor::Green).should eq SpecColor::Green
    end

    it "converts a symbol shorthand" do
      Crystallabs::Helpers::Enums.from(SpecColor, :red).should eq SpecColor::Red
    end

    it "converts a string shorthand case-insensitively" do
      Crystallabs::Helpers::Enums.from(SpecColor, "GREEN").should eq SpecColor::Green
    end

    it "ORs a collection of shorthands" do
      Crystallabs::Helpers::Enums.from(SpecColor, {:red, :blue}).should eq(SpecColor::Red | SpecColor::Blue)
    end

    it "mixes symbols and strings in a collection" do
      Crystallabs::Helpers::Enums.from(SpecColor, [:red, "blue"]).should eq(SpecColor::Red | SpecColor::Blue)
    end

    it "yields the zero value for an empty collection" do
      Crystallabs::Helpers::Enums.from(SpecColor, [] of Crystallabs::Helpers::Enums::Shorthand).should eq SpecColor::None
    end

    it "converts a single-element collection via the same path as a lone shorthand" do
      # The collection overload delegates per-element to the single-shorthand
      # overload, so a one-element collection must equal the scalar conversion.
      Crystallabs::Helpers::Enums.from(SpecColor, {:green}).should eq Crystallabs::Helpers::Enums.from(SpecColor, :green)
    end

    describe "enum_property" do
      it "defaults to the declared value" do
        WidgetWithEnum.new.color.should eq SpecColor::Red
      end

      it "accepts a shorthand via the setter" do
        w = WidgetWithEnum.new
        w.color = :green
        w.color.should eq SpecColor::Green
      end

      it "accepts a collection of shorthands" do
        w = WidgetWithEnum.new
        w.color = {:red, :blue}
        w.color.should eq(SpecColor::Red | SpecColor::Blue)
      end

      it "accepts a shorthand via the initializer" do
        WidgetWithEnum.new("blue").color.should eq SpecColor::Blue
      end

      it "still accepts a real enum value" do
        w = WidgetWithEnum.new
        w.color = SpecColor::Blue
        w.color.should eq SpecColor::Blue
      end
    end
  end

  describe Crystallabs::Helpers::Alias_Methods do
    it "keeps double splat restrictions, so overloads stay distinct" do
      s = Signatures.new
      s.options_alias(a: 1).should eq :int
      s.options_alias(a: "x").should eq :string
    end

    it "aliases a method with an anonymous, restricted block parameter" do
      s = Signatures.new
      s.typed_block_alias { |x, y| x + y }.should eq 3
      s.empty_block_alias { 4 }.should eq 4
    end

    it "aliases a method with free variables" do
      Signatures.new.generic_alias(1, ["a"]).should eq({Int32, String})
    end

    it "aliases a method with external parameter names" do
      s = Signatures.new
      s.external_alias(1).should eq({1, 1, 0})
      s.external_alias(in: 1, to: 2, with: 3).should eq({1, 2, 3})
    end

    it "aliases a method" do
      p = Person.new("John")
      p.name.should eq "John"
      p.full_name.should eq "John"
    end

    it "aliases the previously defined method" do
      Person.new("John").hello.should eq "hi John"
    end

    it "aliases a setter, forwarding the assigned value" do
      g = Gadget.new
      g.set_level = 7
      g.level.should eq 7
    end

    it "aliases the multi-argument index setter, forwarding all positional arguments" do
      bag = Bag.new
      bag.store("a", 5)
      bag["a"].should eq 5
    end

    it "aliases a setter name onto a regular method, forwarding the single value" do
      k = Knob.new
      k.position = 9
      k.level.should eq 9
    end

    it "aliases a method that yields without a declared block parameter" do
      seen = [] of {Int32, String}
      Walker.new.pairs { |num, str| seen << {num, str} }
      seen.should eq [{1, "a"}, {2, "b"}]
    end
  end

  describe Crystallabs::Helpers::Files do
    it "skips system trees, with or without a trailing slash" do
      Crystallabs::Helpers::Files.find_file("/dev", "null").should be_nil
      Crystallabs::Helpers::Files.find_file("/dev/", "null").should be_nil
    end

    it "finds a nested file, a missing file, and does not follow symlinked dirs" do
      root = File.tempname("helpers-spec")
      begin
        Dir.mkdir_p File.join(root, "a", "b")
        File.write File.join(root, "a", "b", "target.txt"), "x"
        Crystallabs::Helpers::Files.find_file(root, "target.txt").should eq File.join(root, "a", "b", "target.txt")
        Crystallabs::Helpers::Files.find_file(root, "missing.txt").should be_nil

        outside = File.tempname("helpers-spec-out")
        begin
          Dir.mkdir_p outside
          File.write File.join(outside, "hidden.txt"), "x"
          root2 = File.tempname("helpers-spec-link")
          begin
            Dir.mkdir_p root2
            File.symlink outside, File.join(root2, "link")
            Crystallabs::Helpers::Files.find_file(root2, "hidden.txt").should be_nil
          ensure
            FileUtils.rm_rf root2
          end
        ensure
          FileUtils.rm_rf outside
        end
      ensure
        FileUtils.rm_rf root
      end
    end
  end

  describe Crystallabs::Helpers::Format do
    it "never rounds up to 1024.0 of a smaller unit" do
      f = Crystallabs::Helpers::Format
      f.humanize_bytes(1024 * 1024 - 1).should eq "1.0MiB"
      f.humanize_bytes(1024_i64**3 - 1).should eq "1.0GiB"
      f.humanize_bytes(1023 * 1024).should eq "1023.0KiB"
    end

    it "scales negative byte counts" do
      Crystallabs::Helpers::Format.humanize_bytes(-842).should eq "-842B"
      Crystallabs::Helpers::Format.humanize_bytes(-3276).should eq "-3.2KiB"
    end

    it "humanizes bytes" do
      f = Crystallabs::Helpers::Format
      f.humanize_bytes(0).should eq "0B"
      f.humanize_bytes(842).should eq "842B"
      f.humanize_bytes(1023).should eq "1023B"
      f.humanize_bytes(1024).should eq "1.0KiB"
      f.humanize_bytes(3276).should eq "3.2KiB"
      f.humanize_bytes(1024_i64**2).should eq "1.0MiB"
    end

    it "caps humanized bytes at PiB" do
      Crystallabs::Helpers::Format.humanize_bytes(1024_i64**5).should eq "1.0PiB"
      Crystallabs::Helpers::Format.humanize_bytes(1024_i64**6).should eq "1024.0PiB"
    end

    it "returns short strings unchanged" do
      Crystallabs::Helpers::Format.truncate("abc", 5).should eq "abc"
      Crystallabs::Helpers::Format.truncate("abcd", 4).should eq "abcd"
    end

    it "truncates with a marker" do
      Crystallabs::Helpers::Format.truncate("abcdef", 4).should eq "abc~"
      Crystallabs::Helpers::Format.truncate("abcdef", 4, '*').should eq "abc*"
      Crystallabs::Helpers::Format.truncate("abcdef", 1).should eq "~"
    end

    it "returns an empty string for zero or negative length" do
      Crystallabs::Helpers::Format.truncate("abcdef", 0).should eq ""
      Crystallabs::Helpers::Format.truncate("abcdef", -3).should eq ""
    end
  end

  describe Crystallabs::Helpers::Streams do
    it "splits lines, strips CR and returns the carry" do
      lines, carry = Crystallabs::Helpers::Streams.extract_lines(Bytes.empty, "a\r\nb\nc".to_slice)
      lines.should eq ["a", "b"]
      String.new(carry).should eq "c"
    end

    it "handles CR and LF split across chunks" do
      lines, carry = Crystallabs::Helpers::Streams.extract_lines(Bytes.empty, "a\r".to_slice)
      lines.should be_empty
      lines, carry = Crystallabs::Helpers::Streams.extract_lines(carry, "\nb\n".to_slice)
      lines.should eq ["a", "b"]
      carry.should be_empty
    end

    it "leaves the carry unchanged for an empty chunk" do
      lines, carry = Crystallabs::Helpers::Streams.extract_lines("par".to_slice, Bytes.empty)
      lines.should be_empty
      String.new(carry).should eq "par"
    end

    it "yields an empty string for a blank line" do
      lines, _ = Crystallabs::Helpers::Streams.extract_lines(Bytes.empty, "a\n\nb\n".to_slice)
      lines.should eq ["a", "", "b"]
    end
  end

  describe Crystallabs::Helpers::BoundedCache do
    it "promotes a cached nil in lru mode without recomputing it" do
      c = Crystallabs::Helpers::BoundedCache(Int32, String?).new(2, lru: true)
      c[1] = nil
      c[2] = "b"
      c.fetch(1) { "recomputed" }.should be_nil
      c[3] = "c"
      c.has_key?(1).should be_true
      c.has_key?(2).should be_false
      c[9]?.should be_nil
      expect_raises(KeyError) { c[9] }
    end

    it "evicts when capacity is lowered" do
      c = Crystallabs::Helpers::BoundedCache(Int32, Int32).new(5)
      5.times { |i| c[i] = i }
      c.capacity = 2
      c.size.should eq 2
      c.has_key?(4).should be_true
      c.capacity = 0
      c.size.should eq 2
    end

    it "evicts a nil key like any other" do
      c = Crystallabs::Helpers::BoundedCache(Int32?, Int32).new(2)
      c[nil] = 0
      5.times { |i| c[i] = i }
      c.size.should eq 2
      c.has_key?(nil).should be_false
    end

    it "evicts the oldest entry past capacity (FIFO)" do
      c = Crystallabs::Helpers::BoundedCache(String, Int32).new(2)
      c["a"] = 1
      c["b"] = 2
      c["a"]
      c["c"] = 3
      c.has_key?("a").should be_false
      c.has_key?("b").should be_true
      c.size.should eq 2
    end

    it "is unbounded for capacity <= 0" do
      c = Crystallabs::Helpers::BoundedCache(Int32, Int32).new(0)
      100.times { |i| c[i] = i }
      c.size.should eq 100
      d = Crystallabs::Helpers::BoundedCache(Int32, Int32).new(-1)
      10.times { |i| d[i] = i }
      d.size.should eq 10
    end

    it "raises on [] miss and returns nil on []? miss" do
      c = Crystallabs::Helpers::BoundedCache(String, Int32).new(2)
      expect_raises(KeyError) { c["x"] }
      c["x"]?.should be_nil
      c["x"] = 1
      c["x"].should eq 1
      c["x"]?.should eq 1
    end

    it "memoizes fetch, including nil values" do
      c = Crystallabs::Helpers::BoundedCache(String, Int32?).new(5)
      calls = 0
      2.times { c.fetch("k") { calls += 1; nil }.should be_nil }
      calls.should eq 1
      c.has_key?("k").should be_true
    end

    it "supports delete, clear, size and has_key?" do
      c = Crystallabs::Helpers::BoundedCache(String, Int32).new(5)
      c["a"] = 1
      c["b"] = 2
      c.delete("a").should eq 1
      c.delete("zz").should be_nil
      c.size.should eq 1
      c.has_key?("a").should be_false
      c.clear
      c.size.should eq 0
    end

    it "iterates in insertion order" do
      c = Crystallabs::Helpers::BoundedCache(String, Int32).new(5)
      c["a"] = 1
      c["b"] = 2
      pairs = [] of {String, Int32}
      c.each { |pair| pairs << pair }
      pairs.should eq [{"a", 1}, {"b", 2}]
    end

    it "promotes on read in lru mode" do
      c = Crystallabs::Helpers::BoundedCache(String, Int32).new(2, lru: true)
      c["a"] = 1
      c["b"] = 2
      c["a"]
      c["c"] = 3
      c.has_key?("a").should be_true
      c.has_key?("b").should be_false
    end

    it "promotes on overwrite in lru mode" do
      c = Crystallabs::Helpers::BoundedCache(String, Int32).new(2, lru: true)
      c["a"] = 1
      c["b"] = 2
      c["a"] = 10
      c["c"] = 3
      c.has_key?("a").should be_true
      c.has_key?("b").should be_false
    end

    it "keys by identity with by_identity" do
      c = Crystallabs::Helpers::BoundedCache(String, Int32).new(5, by_identity: true)
      s1 = String.build { |io| io << "same" }
      s2 = String.build { |io| io << "same" }
      c[s1] = 1
      c[s2] = 2
      c.size.should eq 2
      c[s1].should eq 1
    end
  end

  describe Crystallabs::Helpers::KillRing do
    it "keeps nothing with a negative capacity" do
      r = Crystallabs::Helpers::KillRing.new(-1)
      r.kill "a"
      r.yank.should be_nil
    end

    it "drops the oldest entries when capacity is lowered" do
      r = Crystallabs::Helpers::KillRing.new(3)
      %w[a b c].each { |text| r.kill text; r.interrupt }
      r.capacity = 1
      r.entries.should eq ["c"]
    end

    it "appends kills and yanks the last" do
      r = Crystallabs::Helpers::KillRing.new
      r.yank.should be_nil
      r.kill "a"
      r.interrupt
      r.kill "b"
      r.entries.should eq ["a", "b"]
      r.yank.should eq "b"
    end

    it "merges consecutive kills, appending or prepending" do
      r = Crystallabs::Helpers::KillRing.new
      r.kill "foo"
      r.kill "bar"
      r.yank.should eq "foobar"
      r.kill "pre", prepend: true
      r.yank.should eq "prefoobar"
      r.entries.size.should eq 1
    end

    it "starts a new entry after interrupt" do
      r = Crystallabs::Helpers::KillRing.new
      r.kill "a"
      r.interrupt
      r.kill "b"
      r.entries.should eq ["a", "b"]
    end

    it "trims the oldest entries past capacity" do
      r = Crystallabs::Helpers::KillRing.new(2)
      %w[a b c].each { |text| r.kill text; r.interrupt }
      r.entries.should eq ["b", "c"]
    end

    it "clears entries and resets merging" do
      r = Crystallabs::Helpers::KillRing.new
      r.kill "a"
      r.clear
      r.entries.should be_empty
      r.kill "b"
      r.entries.should eq ["b"]
    end

    it "ignores empty text" do
      r = Crystallabs::Helpers::KillRing.new
      r.kill ""
      r.entries.should be_empty
    end

    it "has a shared default instance" do
      Crystallabs::Helpers::KillRing.default.should be Crystallabs::Helpers::KillRing.default
    end
  end

  describe Crystallabs::Helpers::RunningAverage do
    it "averages over a sliding window" do
      a = Crystallabs::Helpers::RunningAverage.new(3)
      a.avg(1)
      a.avg(2)
      a.avg(3).should eq 2
      a.avg(6).should eq 3
    end

    it "rejects a non-positive capacity" do
      expect_raises(ArgumentError) { Crystallabs::Helpers::RunningAverage.new(0) }
      expect_raises(ArgumentError) { Crystallabs::Helpers::RunningAverage.new(-1) }
    end
  end
end
