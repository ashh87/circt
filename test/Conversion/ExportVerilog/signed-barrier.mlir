// RUN: circt-opt %s -export-verilog -o /dev/null | FileCheck %s

// A signed result is wrapped in `$signed(...)` where a context-propagating
// unsigned operator could widen it; an operand of a concatenation or an
// array literal is self-determined, so it needs no outer wrapper.

// CHECK-LABEL: module SignedBarrier(
hw.module @SignedBarrier(in %a: i8, in %n: i8, in %b: i8,
                         out c: i16, out d: i8, out e: !hw.array<2xi8>) {
  // CHECK: assign c = {$signed(a) >>> n, b};
  %s0 = comb.shrs %a, %n : i8
  %c = comb.concat %s0, %b : i8, i8
  // CHECK: assign d = $signed($signed(a) >>> n) + b;
  %s1 = comb.shrs %a, %n : i8
  %d = comb.add %s1, %b : i8
  // CHECK: assign e = {{[{][{]}}$signed(a) >>> n}, {b}};
  %s2 = comb.shrs %a, %n : i8
  %e = hw.array_create %s2, %b : i8
  hw.output %c, %d, %e : i16, i8, !hw.array<2xi8>
}
