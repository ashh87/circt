// RUN: circt-opt %s -export-verilog --split-input-file | FileCheck %s --strict-whitespace 

!fooTy = !hw.struct<bar: i4>

module attributes {circt.loweringOptions="svPortDeclStyle=wire"} {
// CHECK-LABEL: module Foo(
// CHECK-NEXT:    input  wire                                   a,
// CHECK-NEXT:    input  wire struct packed {logic [3:0] bar; } foo,
// CHECK-NEXT:    output wire [2:0]                             x
// CHECK:       endmodule
hw.module @Foo(in %a: i1, in %foo: !fooTy, out x: i3) {
  %c0_i3 = hw.constant 0 : i3
  hw.output %c0_i3 : i3
}
}

// -----

// alwaysEmitBeginEnd forces begin/end even for single-statement bodies.
module attributes {circt.loweringOptions="alwaysEmitBeginEnd"} {
// CHECK-LABEL: module AlwaysBeginEnd(
hw.module @AlwaysBeginEnd(in %cond: i1, in %fd: i32, in %clock: i1) {
  sv.always posedge %clock {
    // CHECK:      always @(posedge clock) begin
    // CHECK-NEXT:   if (cond) begin
    // CHECK-NEXT:     $fwrite
    // CHECK-NEXT:   end
    // CHECK-NEXT: end
    sv.if %cond {
      sv.fwrite %fd, "single\n"
    }
  }
}
}

// -----

// minimalBeginEnd: begin/end only around two or more statements of a block's
// own, or where an else would bind to a nested if; `end else` on one line.
module attributes {circt.loweringOptions="minimalBeginEnd"} {
// CHECK-LABEL: module MinimalBeginEnd(
hw.module @MinimalBeginEnd(in %a: i1, in %b: i1, in %fd: i32, in %clock: i1) {
  // An empty case item is a null statement.
  // CHECK:      always @(posedge clock)
  // CHECK-NEXT:   case (a)
  // CHECK-NEXT:     1'b1:
  // CHECK-NEXT:       $fwrite(fd, "one\n");
  // CHECK-NEXT:     default: ;
  // CHECK-NEXT:   endcase
  sv.always posedge %clock {
    sv.case %a : i1
    case b1: {
      sv.fwrite %fd, "one\n"
    }
    default: {
    ^bb0:
    }
  }
  // CHECK:      always @(posedge clock)
  // CHECK-NEXT:   if (a)
  // CHECK-NEXT:     if (b)
  // CHECK-NEXT:       $fwrite(fd, "nested\n");
  sv.always posedge %clock {
    sv.if %a {
      sv.if %b {
        sv.fwrite %fd, "nested\n"
      }
    }
  }
  // CHECK:      always @(posedge clock)
  // CHECK-NEXT:   if (a) begin
  // CHECK-NEXT:     if (b)
  // CHECK-NEXT:       $fwrite(fd, "then\n");
  // CHECK-NEXT:   end else
  // CHECK-NEXT:     $fwrite(fd, "else\n");
  sv.always posedge %clock {
    sv.if %a {
      sv.if %b {
        sv.fwrite %fd, "then\n"
      }
    } else {
      sv.fwrite %fd, "else\n"
    }
  }
  // CHECK:      always @(posedge clock)
  // CHECK-NEXT:   if (a)
  // CHECK-NEXT:     if (b)
  // CHECK-NEXT:       $fwrite(fd, "inner then\n");
  // CHECK-NEXT:     else
  // CHECK-NEXT:       $fwrite(fd, "inner else\n");
  // CHECK-NEXT:   else
  // CHECK-NEXT:     $fwrite(fd, "outer else\n");
  sv.always posedge %clock {
    sv.if %a {
      sv.if %b {
        sv.fwrite %fd, "inner then\n"
      } else {
        sv.fwrite %fd, "inner else\n"
      }
    } else {
      sv.fwrite %fd, "outer else\n"
    }
  }
  // CHECK:      always @(posedge clock) begin
  // CHECK-NEXT:   if (a) begin
  // CHECK-NEXT:     $fwrite(fd, "one\n");
  // CHECK-NEXT:     $fwrite(fd, "two\n");
  // CHECK-NEXT:   end else if (b)
  // CHECK-NEXT:     $fwrite(fd, "three\n");
  // CHECK-NEXT:   $fwrite(fd, "four\n");
  // CHECK-NEXT: end
  sv.always posedge %clock {
    sv.if %a {
      sv.fwrite %fd, "one\n"
      sv.fwrite %fd, "two\n"
    } else {
      sv.if %b {
        sv.fwrite %fd, "three\n"
      }
    }
    sv.fwrite %fd, "four\n"
  }
}
}

// -----

// portVariables: an output read from a variable is that variable, declared
// in the port list (a variable two outputs read is one of them, and the other
// is assigned); groupDeclarations: one declaration for consecutive variables
// of the same type.
module attributes {circt.loweringOptions="portVariables,groupDeclarations,svVarDeclStyle=logic,locationInfoStyle=none"} {
// CHECK-LABEL: module PortVariables(
// CHECK-NEXT:    input  logic       clock,
// CHECK-NEXT:    input  logic [7:0] d,
// CHECK-NEXT:    output logic [7:0] q,
// CHECK-NEXT:                       r,
// CHECK-NEXT:                       s
// CHECK-NEXT:  );
// CHECK-EMPTY:
// CHECK-NEXT:    logic [7:0] x, y;
// CHECK-NEXT:    always_ff @(posedge clock) begin
// CHECK-NEXT:      q <= d;
// CHECK-NEXT:      x <= q;
// CHECK-NEXT:      y <= x;
// CHECK-NEXT:      r <= y;
// CHECK-NEXT:    end // always_ff @(posedge)
// CHECK-NEXT:    assign s = q;
// CHECK-NEXT:  endmodule
hw.module @PortVariables(in %clock: i1, in %d: i8, out q: i8, out r: i8, out s: i8) {
  %q_reg = sv.var : !sv.var<i8>
  %0 = sv.read_inout %q_reg : !sv.var<i8>
  %x = sv.var : !sv.var<i8>
  %1 = sv.read_inout %x : !sv.var<i8>
  %y = sv.var : !sv.var<i8>
  %2 = sv.read_inout %y : !sv.var<i8>
  %r_reg = sv.var : !sv.var<i8>
  %3 = sv.read_inout %r_reg : !sv.var<i8>
  sv.alwaysff(posedge %clock) {
    sv.passign %q_reg, %d : !sv.var<i8>, i8
    sv.passign %x, %0 : !sv.var<i8>, i8
    sv.passign %y, %1 : !sv.var<i8>, i8
    sv.passign %r_reg, %2 : !sv.var<i8>, i8
  }
  hw.output %0, %3, %0 : i8, i8, i8
}
}

// -----

module attributes {circt.loweringOptions="caseInsensitiveKeywords"} {
  // CHECK-LABEL: caseInsensitiveKeywords
  hw.module @caseInsensitiveKeywords() {}
  // CHECK:      module MODULE_0
  // CHECK:        input  Module_0,
  // CHECK-NEXT:   output MoDuLe_0
  // CHECK:        assign MoDuLe_0 = Module_0;
  hw.module @MODULE(in %Module: i1, out MoDuLe: i1) {
    hw.output %Module : i1
  }
}

// -----

!barTy = !hw.struct<bar: i4>

module attributes {circt.loweringOptions="svPortDeclStyle=varLogic"} {
// CHECK-LABEL: module Bar(
// CHECK-NEXT:    input  var logic                                   a,
// CHECK-NEXT:    input  var logic [3:0]                             b,
// CHECK-NEXT:    input  struct packed {logic [3:0] bar; } bar,
// CHECK-NEXT:    output var logic [2:0]                             c
// CHECK:       endmodule
hw.module @Bar(in %a: i1, in %b: i4, in %bar: !barTy, out c: i3) {
  %c0_i3 = hw.constant 0 : i3
  hw.output %c0_i3 : i3
}
}

// -----

module attributes {circt.loweringOptions="svPortDeclStyle=varLogic"} {
// CHECK-LABEL: module Grouped(
// CHECK-NEXT:    input  var logic [3:0] p,
// CHECK-NEXT:                           q,
// CHECK-NEXT:    output var logic [2:0] x
// CHECK:       endmodule
hw.module @Grouped(in %p: i4, in %q: i4, out x: i3) {
  %c0_i3 = hw.constant 0 : i3
  hw.output %c0_i3 : i3
}
}

// -----

module attributes {circt.loweringOptions="disallowReplicate"} {
// CHECK-LABEL: module ReplicateOptOut(
hw.module @ReplicateOptOut(in %arg0: i7, in %arg1: i1, out r1: i21, out r2: i4, out r3: i16) {
  // CHECK: assign r1 = {arg0, arg0, arg0};
  %r1 = comb.replicate %arg0 : (i7) -> i21
  // CHECK: assign r2 = {arg1, arg1, arg1, arg1};
  %r2 = comb.replicate %arg1 : (i1) -> i4
  // CHECK{LITERAL}: assign r3 = {{arg0, arg1}, {arg0, arg1}};
  %c = comb.concat %arg0, %arg1 : i7, i1
  %r3 = comb.replicate %c : (i8) -> i16
  hw.output %r1, %r2, %r3 : i21, i4, i16
}
}


// -----

// minimalBeginEnd: an always_ff with a reset as written by hand, the reset
// `if` its one statement (no begin/end around it, no `end // always_ff`
// comment), the body as the `else`, an `else if` chain when the body is one
// if-else, and no `else` when the body is empty.
module attributes {circt.loweringOptions="minimalBeginEnd"} {
// CHECK-LABEL: module AsyncResetLayout(
hw.module @AsyncResetLayout(in %clock: i1, in %rst: i1, in %rst_n: i1, in %a: i1, in %b: i1, in %d: i8) {
  %c0_i8 = hw.constant 0 : i8
  %c1_i8 = hw.constant 1 : i8
  %q = sv.reg : !hw.inout<i8>
  %r = sv.reg : !hw.inout<i8>
  // CHECK:      always_ff @(posedge clock or posedge rst)
  // CHECK-NEXT:   if (rst) begin
  // CHECK-NEXT:     q <= 8'h0;
  // CHECK-NEXT:     r <= 8'h0;
  // CHECK-NEXT:   end else if (a)
  // CHECK-NEXT:     q <= d;
  // CHECK-NEXT:   else if (b)
  // CHECK-NEXT:     r <= d;
  // CHECK-NEXT:   else
  // CHECK-NEXT:     q <= 8'h1;
  sv.alwaysff(posedge %clock) {
    sv.if %a {
      sv.passign %q, %d : i8
    } else {
      sv.if %b {
        sv.passign %r, %d : i8
      } else {
        sv.passign %q, %c1_i8 : i8
      }
    }
  } (asyncreset : posedge %rst) {
    sv.passign %q, %c0_i8 : i8
    sv.passign %r, %c0_i8 : i8
  }
  // CHECK-NEXT: always_ff @(posedge clock or negedge rst_n)
  // CHECK-NEXT:   if (!rst_n)
  // CHECK-NEXT:     q <= 8'h0;
  // CHECK-NEXT:   else
  // CHECK-NEXT:     q <= d;
  sv.alwaysff(posedge %clock) {
    sv.passign %q, %d : i8
  } (asyncreset : negedge %rst_n) {
    sv.passign %q, %c0_i8 : i8
  }
  // CHECK-NEXT: always_ff @(posedge clock)
  // CHECK-NEXT:   if (rst)
  // CHECK-NEXT:     r <= 8'h0;
  // CHECK-NEXT: endmodule
  sv.alwaysff(posedge %clock) {
  } (syncreset : posedge %rst) {
    sv.passign %r, %c0_i8 : i8
  }
}
}

// -----

// logicalNotConditions, instanceLocationOnce; a bit select under a unary
// operator has no parentheses; a slice of an input declared after an output
// is named after that input.
module attributes {circt.loweringOptions="logicalNotConditions,instanceLocationOnce"} {
hw.module.extern @Leaf(in %a: i1, out b: i1)
// CHECK-LABEL: module HandStyle(
hw.module @HandStyle(in %clock: i1, in %rst_n: i1, out ready: i1, in %data: i8) {
  %true = hw.constant true
  %off = comb.xor %rst_n, %true : i1
  %b7 = comb.extract %data from 7 : (i8) -> i1
  %nb7 = comb.xor %b7, %true : i1
  %b0 = comb.extract %data from 0 : (i8) -> i1
  %q = sv.reg : !hw.inout<i1>
  // CHECK:      wire _data_0 = data[0];
  // CHECK:      always_ff @(posedge clock) begin
  // CHECK-NEXT:   if (!rst_n)
  // CHECK-NEXT:     q <= ~data[7];
  sv.alwaysff(posedge %clock) {
    sv.if %off {
      sv.passign %q, %nb7 : i1
    }
  }
  // CHECK:      always_ff @(posedge _data_0)
  %p = sv.reg : !hw.inout<i1>
  sv.alwaysff(posedge %b0) {
    sv.passign %p, %b7 : i1
  }
  // CHECK:      Leaf leaf (	// leaf.v:1:2
  // CHECK-NEXT:   .a (data[7]),
  // CHECK-NEXT:   .b (ready)
  // CHECK-NEXT: );{{$}}
  %l = hw.instance "leaf" @Leaf(a: %b7: i1) -> (b: i1) loc("leaf.v":1:2)
  hw.output %l : i1
}
}
