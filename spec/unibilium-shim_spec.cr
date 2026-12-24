require "./spec_helper"

class Unibilium::XwR
  include ::Unibilium::Terminfo::Shim::RunMethods
  getter terminfo

  def initialize
    @terminfo = ::Unibilium.dummy
  end
end

class Unibilium::XwA
  include ::Unibilium::Terminfo::Shim::AliasMethods

  def initialize
    @terminfo = ::Unibilium.dummy
  end
end

describe Unibilium::Terminfo::Shim do
  it "works for bools" do
    x = Unibilium::XwR.new
    expect_raises Exception, "Boolean capability ceol_standout_glitch (ceol_standout_glitch) is unsupported in the current terminal" do
      x.ceol_standout_glitch
    end
    expect_raises Exception, "Boolean capability xhp (ceol_standout_glitch) is unsupported in the current terminal" do
      x.xhp
    end
    x.ceol_standout_glitch?.should be_nil

    x.terminfo.set(Unibilium::Entry::Boolean::Ceol_standout_glitch, true)
    x.ceol_standout_glitch?.should be_true
    x.xhp.should be_true
    x.xhp?.should be_true
  end

  it "works for nums" do
    x = Unibilium::XwR.new
    expect_raises Exception, "Numeric capability columns (columns) is unsupported in the current terminal" do
      x.columns
    end
    x.columns?.should be_nil

    x.terminfo.set(Unibilium::Entry::Numeric::Columns, 80)
    x.cols?.should eq 80
    x.co.should eq 80
    x.columns?.should eq 80
  end

  it "works for strings" do
    x = Unibilium::XwR.new
    expect_raises Exception, "String capability bell (bell) is unsupported in the current terminal" do
      x.bell
    end
    x.bl?.should be_nil

    x.terminfo.set(Unibilium::Entry::String::Bell, "\a")
    x.bel?.should eq Bytes[7]
    x.bl.should eq Bytes[7]
    x.bell?.should eq Bytes[7]

    # Without arguments the raw format string is returned, with them it's run.
    x.terminfo.set(Unibilium::Entry::String::Cursor_address, "\e[%i%p1%d;%p2%dH")
    x.cursor_address.should eq "\e[%i%p1%d;%p2%dH".to_slice
    x.cursor_address(10, 20).should eq Bytes[27, 91, 49, 49, 59, 50, 49, 72]
    x.cup?(10, 20).should eq Bytes[27, 91, 49, 49, 59, 50, 49, 72]

    # The returned Bytes is a copy, so modifying it doesn't affect terminfo.
    x.bell[0] = 8_u8
    x.bell.should eq Bytes[7]
  end

  it "writes strings into an IO" do
    x = Unibilium::XwR.new
    io = IO::Memory.new

    expect_raises Exception, "String capability cup (cursor_address) is unsupported in the current terminal" do
      x.cup(io, 10, 20)
    end
    x.cup?(io, 10, 20).should be_nil
    io.empty?.should be_true

    x.terminfo.set(Unibilium::Entry::String::Cursor_address, "\e[%i%p1%d;%p2%dH")
    x.cursor_address(io, 10, 20).should be_true
    io.to_slice.should eq Bytes[27, 91, 49, 49, 59, 50, 49, 72]

    io.clear
    x.cursor_address?(io).should be_true
    io.to_slice.should eq "\e[%i%p1%d;%p2%dH".to_slice

    io.clear
    x.cup?(io, 10, 20).should be_true
    io.to_slice.should eq Bytes[27, 91, 49, 49, 59, 50, 49, 72]
  end

  it "drops padding when writing uninterpreted strings into an IO" do
    x = Unibilium::XwR.new
    io = IO::Memory.new
    raw = "\e[?5h$$<100/>\e[?5l"

    x.terminfo.set(Unibilium::Entry::String::Flash_screen, raw)
    x.flash_screen(io)
    x.flash?(io)
    io.to_s.should eq "\e[?5h$\e[?5l" * 2

    # Also next to a literal `%` and in all padding forms; anything else stays.
    {
      "\e%!1\e[1m$<2>\e%!0"  => "\e%!1\e[1m\e%!0",
      "$<1.5*/>a$<.5>$<20*>" => "a",
      "$<>a$<x>$$<5"         => "$<>a$<x>$$<5",
      "%p1%d$<5>"            => "%p1%d",
    }.each do |cap, written|
      io.clear
      x.terminfo.set(Unibilium::Entry::String::Enter_bold_mode, cap)
      x.bold(io)
      io.to_s.should eq written
    end

    # The returned string is still the raw one.
    x.flash.should eq raw.to_slice
  end

  it "accesses capabilities by string name via #[] and #[]?" do
    t = ::Unibilium.dummy
    shim = Unibilium::Terminfo::Shim.new t

    # Unknown / absent capabilities
    shim["nonexistent_capability"]?.should be_nil
    shim["columns"]?.should be_nil
    expect_raises Exception, "Capability columns is unsupported in the current terminal" do
      shim["columns"]
    end

    # Numeric, accessed by both long and short names
    t.set(Unibilium::Entry::Numeric::Columns, 80)
    shim["columns"]?.should eq 80
    shim["co"].should eq 80

    # Boolean
    t.set(Unibilium::Entry::Boolean::Auto_left_margin, true)
    shim["auto_left_margin"]?.should be_true
    shim["bw"].should be_true

    # String, returned as Bytes
    t.set(Unibilium::Entry::String::Bell, "\a")
    shim["bell"]?.should eq Bytes[7]
    shim["bl"].should eq Bytes[7]
  end

  it "exposes the Aliases lookup table" do
    Unibilium::Terminfo::Shim::Aliases["ceol_standout_glitch"].should eq Unibilium::Entry::Boolean::Ceol_standout_glitch
    Unibilium::Terminfo::Shim::Aliases["xhp"].should eq Unibilium::Entry::Boolean::Ceol_standout_glitch
    Unibilium::Terminfo::Shim::Aliases["xs"].should eq Unibilium::Entry::Boolean::Ceol_standout_glitch
    Unibilium::Terminfo::Shim::Aliases["YI"].should eq Unibilium::Entry::String::Set_pglen_inch
  end

  it "has working alias methods" do
    x = Unibilium::XwA.new
    x.ceol_standout_glitch.should eq Unibilium::Entry::Boolean::Ceol_standout_glitch
    x.xhp.should eq Unibilium::Entry::Boolean::Ceol_standout_glitch
    x.xs.should eq Unibilium::Entry::Boolean::Ceol_standout_glitch

    x.magic_cookie_glitch.should eq Unibilium::Entry::Numeric::Magic_cookie_glitch
    x.xmc.should eq Unibilium::Entry::Numeric::Magic_cookie_glitch
    x.sg.should eq Unibilium::Entry::Numeric::Magic_cookie_glitch

    x.bell.should eq Unibilium::Entry::String::Bell
    x.bel.should eq Unibilium::Entry::String::Bell
    x.bl.should eq Unibilium::Entry::String::Bell
  end
end
