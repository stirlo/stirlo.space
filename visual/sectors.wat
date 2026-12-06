;; Mix four catalog words at once. The worker copies out the requested range.
(module
  (memory (export "memory") 1 1)
  (func (export "fill") (param $seed i32) (param $first i32) (param $count i32)
    (local $offset i32)
    (local $limit i32)
    (local $number i32)
    (local $v v128)
    (local.set $limit (i32.shl (local.get $count) (i32.const 5)))
    (if (i32.gt_u (local.get $limit) (i32.const 2048)) (then (return)))
    (local.set $number (i32.shl (local.get $first) (i32.const 3)))
    (block $done
      (loop $next
        (br_if $done (i32.ge_u (local.get $offset) (local.get $limit)))
        (local.set $v
          (i32x4.add
            (i32x4.splat (local.get $seed))
            (i32x4.mul
              (i32x4.add (i32x4.splat (local.get $number)) (v128.const i32x4 1 2 3 4))
              (i32x4.splat (i32.const 0x9e3779b9)))))
        (local.set $v (i32x4.mul (v128.xor (local.get $v) (i32x4.shr_u (local.get $v) (i32.const 16))) (i32x4.splat (i32.const 0x7feb352d))))
        (local.set $v (i32x4.mul (v128.xor (local.get $v) (i32x4.shr_u (local.get $v) (i32.const 15))) (i32x4.splat (i32.const 0x846ca68b))))
        (v128.store (local.get $offset) (v128.xor (local.get $v) (i32x4.shr_u (local.get $v) (i32.const 16))))
        (local.set $offset (i32.add (local.get $offset) (i32.const 16)))
        (local.set $number (i32.add (local.get $number) (i32.const 4)))
        (br $next))))
)
