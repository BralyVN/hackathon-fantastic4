import Foundation

/**
 Chép từ XaoV8.kt của bản Android: Array.prototype.sort của V8 (Chrome) với hàm so sánh `()=>r()-.5`.
 Bản web xáo các ô rải cây bằng cách này; gọi so sánh đúng thứ tự như V8 thì cây nằm đúng chỗ như web và Android.
 lt(): một lần so sánh "trước nhỏ hơn sau" — với hàm so sánh ngẫu nhiên chỉ là r() < .5.
 */
enum XaoV8 {
    static func sort<T>(_ a: inout [T], _ lt: () -> Bool) {
        let n = a.count
        if n < 2 { return }
        if n <= 15 { binsort(&a, 0, 1, n, lt); return }
        withoutActuallyEscaping(lt) { e in let ts = Ts(a, e); ts.chay(); a = ts.a }
    }

    fileprivate static func binsort<T>(_ a: inout [T], _ lo: Int, _ start0: Int, _ hi: Int, _ lt: () -> Bool) {
        var start = start0 == lo ? start0 + 1 : start0
        while start < hi {
            var l = lo, r = start; let p = a[start]
            while l < r { let m = l + ((r - l) >> 1); if lt() { r = m } else { l = m + 1 } }
            var q = start; while q > l { a[q] = a[q - 1]; q -= 1 }
            a[l] = p; start += 1
        }
    }

    private final class Ts<T> {
        var a: [T]; let lt: () -> Bool
        var minGallop = 7
        var runB: [Int] = [], runL: [Int] = []
        init(_ a: [T], _ lt: @escaping () -> Bool) { self.a = a; self.lt = lt }

        func countRun(_ lo: Int, _ hi: Int) -> Int {
            if lo + 1 == hi { return 1 }
            var len = 2; let desc = lt()
            if lo + 2 < hi { for _ in (lo + 2)..<hi { let o = lt(); if desc { if !o { break } } else { if o { break } }; len += 1 } }
            if desc { var i = lo, j = lo + len - 1; while i < j { a.swapAt(i, j); i += 1; j -= 1 } }
            return len
        }
        func gl(_ len: Int, _ hint: Int) -> Int {
            var ofs = 1, last = 0
            if lt() { let max = len - hint; while ofs < max { if lt() { last = ofs; ofs = (ofs << 1) + 1 } else { break } }; if ofs > max { ofs = max }; last += hint; ofs += hint }
            else { let max = hint + 1; while ofs < max { if lt() { break }; last = ofs; ofs = (ofs << 1) + 1 }; if ofs > max { ofs = max }; let k = last; last = hint - ofs; ofs = hint - k }
            last += 1
            while last < ofs { let m = last + ((ofs - last) >> 1); if lt() { last = m + 1 } else { ofs = m } }
            return ofs
        }
        func gr(_ len: Int, _ hint: Int) -> Int {
            var ofs = 1, last = 0
            if lt() { let max = hint + 1; while ofs < max { if lt() { last = ofs; ofs = (ofs << 1) + 1 } else { break } }; if ofs > max { ofs = max }; let k = last; last = hint - ofs; ofs = hint - k }
            else { let max = len - hint; while ofs < max { if lt() { break }; last = ofs; ofs = (ofs << 1) + 1 }; if ofs > max { ofs = max }; last += hint; ofs += hint }
            last += 1
            while last < ofs { let m = last + ((ofs - last) >> 1); if lt() { ofs = m } else { last = m + 1 } }
            return ofs
        }

        func mergeLo(_ b1: Int, _ na0: Int, _ b2: Int, _ nb0: Int) {
            var na = na0, nb = nb0
            let t = Array(a[b1..<(b1 + na)]); var pa = 0, pb = b2, d = b1
            a[d] = a[pb]; d += 1; pb += 1; nb -= 1; var mg = minGallop
            func copyB() { for i in 0..<nb { a[d + i] = a[pb + i] }; a[d + nb] = t[pa] }
            out: do {
                if nb == 0 { break out }
                if na == 1 { copyB(); return }
                while true {
                    var ac = 0, bc = 0
                    while true {
                        if lt() { a[d] = a[pb]; d += 1; pb += 1; bc += 1; ac = 0; nb -= 1; if nb == 0 { break out }; if bc >= mg { break } }
                        else { a[d] = t[pa]; d += 1; pa += 1; ac += 1; bc = 0; na -= 1; if na == 1 { minGallop = mg; copyB(); return }; if ac >= mg { break } }
                    }
                    mg += 1
                    repeat {
                        mg -= mg > 1 ? 1 : 0; minGallop = mg
                        var k = gr(na, 0); ac = k
                        if k != 0 { for i in 0..<k { a[d + i] = t[pa + i] }; d += k; pa += k; na -= k; if na == 1 { copyB(); return }; if na == 0 { break out } }
                        a[d] = a[pb]; d += 1; pb += 1; nb -= 1; if nb == 0 { break out }
                        k = gl(nb, 0); bc = k
                        if k != 0 { for i in 0..<k { a[d + i] = a[pb + i] }; d += k; pb += k; nb -= k; if nb == 0 { break out } }
                        a[d] = t[pa]; d += 1; pa += 1; na -= 1; if na == 1 { copyB(); return }
                    } while ac >= 7 || bc >= 7
                    mg += 1; minGallop = mg
                }
            }
            for i in 0..<max(0, na) { a[d + i] = t[pa + i] }
        }

        func mergeHi(_ b1: Int, _ na0: Int, _ b2: Int, _ nb0: Int) {
            var na = na0, nb = nb0
            let t = Array(a[b2..<(b2 + nb)]); var pa = b1 + na - 1, pb = nb - 1, d = b2 + nb - 1
            a[d] = a[pa]; d -= 1; pa -= 1; na -= 1; var mg = minGallop
            func copyA() { d -= na; pa -= na; var i = na; while i >= 1 { a[d + i] = a[pa + i]; i -= 1 }; a[d] = t[pb] }
            out: do {
                if na == 0 { break out }
                if nb == 1 { copyA(); return }
                while true {
                    var ac = 0, bc = 0
                    while true {
                        if lt() { a[d] = a[pa]; d -= 1; pa -= 1; ac += 1; bc = 0; na -= 1; if na == 0 { break out }; if ac >= mg { break } }
                        else { a[d] = t[pb]; d -= 1; pb -= 1; bc += 1; ac = 0; nb -= 1; if nb == 1 { minGallop = mg; copyA(); return }; if bc >= mg { break } }
                    }
                    mg += 1
                    repeat {
                        mg -= mg > 1 ? 1 : 0; minGallop = mg
                        var k = gr(na, na - 1); k = na - k; ac = k
                        if k != 0 { d -= k; pa -= k; var i = k; while i >= 1 { a[d + i] = a[pa + i]; i -= 1 }; na -= k; if na == 0 { break out } }
                        a[d] = t[pb]; d -= 1; pb -= 1; nb -= 1; if nb == 1 { copyA(); return }
                        k = gl(nb, nb - 1); k = nb - k; bc = k
                        if k != 0 { d -= k; pb -= k; for i in 1...k { a[d + i] = t[pb + i] }; nb -= k; if nb == 1 { copyA(); return }; if nb == 0 { break out } }
                        a[d] = a[pa]; d -= 1; pa -= 1; na -= 1; if na == 0 { break out }
                    } while ac >= 7 || bc >= 7
                    mg += 1; minGallop = mg
                }
            }
            for i in 0..<max(0, nb) { a[d - (nb - 1) + i] = t[i] }
        }

        func mergeAt(_ i: Int) {
            var b1 = runB[i], l1 = runL[i]; let b2 = runB[i + 1]; var l2 = runL[i + 1]
            runL[i] = l1 + l2; runB.remove(at: i + 1); runL.remove(at: i + 1)
            let k = gr(l1, 0); b1 += k; l1 -= k; if l1 == 0 { return }
            l2 = gl(l2, l2 - 1); if l2 == 0 { return }
            if l1 <= l2 { mergeLo(b1, l1, b2, l2) } else { mergeHi(b1, l1, b2, l2) }
        }
        func collapse() {
            while runB.count > 1 {
                var k = runB.count - 2
                if (k > 0 && runL[k - 1] <= runL[k] + runL[k + 1]) || (k > 1 && runL[k - 2] <= runL[k - 1] + runL[k]) { if runL[k - 1] < runL[k + 1] { k -= 1 }; mergeAt(k) }
                else if runL[k] <= runL[k + 1] { mergeAt(k) } else { break }
            }
        }
        func force() { while runB.count > 1 { var k = runB.count - 2; if k > 0 && runL[k - 1] < runL[k + 1] { k -= 1 }; mergeAt(k) } }

        func chay() {
            let n = a.count
            var sh = 0; while (n >> sh) >= 64 { sh += 1 }
            let q = n >> sh, e = n & ((1 << sh) - 1), f = 1 << sh; var acc = 0
            var lo = 0, rem = n
            while rem > 0 {
                acc += e; let minrun: Int; if acc >= f { acc -= f; minrun = q + 1 } else { minrun = q }
                var cur = countRun(lo, lo + rem)
                if cur < minrun { let fl = min(minrun, rem); XaoV8.binsort(&a, lo, lo + cur, lo + fl, lt); cur = fl }
                runB.append(lo); runL.append(cur); collapse(); lo += cur; rem -= cur
            }
            force()
        }
    }
}
