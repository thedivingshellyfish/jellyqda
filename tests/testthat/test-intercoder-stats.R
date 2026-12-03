# Agreement measures (R/intercoder_stats.R)

test_that("agreement statistics match textbook values", {
  st <- jellyqda:::.ic_stats
  # Krippendorff (2011, 'Computing Krippendorff's alpha', binary example): alpha = 0.095
  s <- st(1, 1, 3, 5)
  expect_equal(round(s$alpha, 3), 0.095)
  expect_equal(s$agreement, 0.6)
  expect_equal(round(s$kappa, 4), round((0.6 - 0.56) / 0.44, 4))
  # hand-computed: po = .7, pe = .5 -> kappa = .4; BP = 2po - 1
  s <- st(20, 5, 10, 15)
  expect_equal(s$kappa, 0.4); expect_equal(s$kappa_bp, 0.4); expect_equal(s$agreement, 0.7)
  # perfect agreement
  s <- st(4, 0, 0, 6)
  expect_equal(s$kappa, 1); expect_equal(s$alpha, 1)
  # code nobody used: undefined, not NaN
  s <- st(0, 0, 0, 10)
  expect_true(is.na(s$kappa)); expect_true(is.na(s$alpha)); expect_equal(s$agreement, 1)
  expect_false(is.nan(s$kappa))
  # vectorised + ratings after Landis & Koch
  expect_length(st(c(1, 2), c(0, 1), c(0, 1), c(3, 3))$kappa, 2)
  expect_equal(jellyqda:::.ic_rating(c(-0.1, 0.1, 0.3, 0.5, 0.7, 0.9, NA)),
               c("schlecht", "etwas", "ausreichend", "mittelm\u00e4\u00dfig", "substanziell",
                 "fast vollkommen", NA))
})

test_that("rating and colour use the shown two-decimal value (Landis & Koch)", {
  rt <- jellyqda:::.ic_rating; num <- jellyqda:::.ic_num; cl <- jellyqda:::.ic_class
  sh <- jellyqda:::.ic_shown
  # boundaries: the word always belongs to the number that is shown
  expect_equal(rt(c(0.2049, 0.2051, 0.4049, 0.4051, 0.6049, 0.6051, 0.8049, 0.8051)),
               c("etwas", "ausreichend", "ausreichend", "mittelmäßig",
                 "mittelmäßig", "substanziell", "substanziell", "fast vollkommen"))
  # values ending in 5 round half away from zero, on every operating system
  # (CI found Windows printing 0.805 as "0.80" and Linux as "0.81" via formatC)
  expect_equal(num(0.205), "0,21"); expect_equal(rt(0.205), "ausreichend")
  expect_equal(num(0.605), "0,61"); expect_equal(rt(0.605), "substanziell")
  expect_equal(num(0.805), "0,81"); expect_equal(rt(0.805), "fast vollkommen")
  expect_equal(num(c(0.405, 0.665, 0.125, -0.125)), c("0,41", "0,67", "0,13", "-0,13"))
  expect_equal(num(100 * 0.8125, 1), "81,3")
  expect_equal(cl(c(0.605, 0.6049, 0.405, 0.4049)), c("ic-hi", "ic-mid", "ic-mid", "ic-lo"))
  # real 2x2 table: kappa = 1148/5600 = 0.205 exactly; before 0.11.0.9001 shown
  # as "0.20" (Linux) but rated "fair" -- now "0.21", "fair"
  k <- jellyqda:::.ic_stats(37, 25, 17, 27)$kappa
  expect_equal(num(k), "0,21"); expect_equal(rt(k), "ausreichend")
  # no "-0,00": a kappa just below zero is shown and rated as 0
  k <- jellyqda:::.ic_stats(1, 1, 14, 13)$kappa
  expect_true(k < 0)
  expect_equal(num(k), "0,00"); expect_equal(rt(k), "etwas"); expect_identical(sh(k), 0)
  expect_equal(rt(-0.006), "schlecht")
  # the shown value equals exact rounding of the fraction (integer arithmetic)
  g <- expand.grid(a = 0:30, b = 0:15, c = 0:15, d = 0:30)
  n <- g$a + g$b + g$c + g$d
  S <- (g$a + g$b) * (g$a + g$c) + (g$c + g$d) * (g$b + g$d)
  nu <- n * (g$a + g$d) - S; de <- n^2 - S; ok <- de > 0
  exact <- sign(nu[ok]) * ((200 * abs(nu[ok]) + de[ok]) %/% (2 * de[ok])) / 100
  expect_equal(sh(nu[ok] / de[ok]), exact)
  # every shown value maps to exactly one word: rating the shown number again changes nothing
  ks <- jellyqda:::.ic_stats(rep(0:20, each = 21), 3, rep(0:20, 21), 15)$kappa
  expect_equal(rt(ks), rt(sh(ks)))
  expect_equal(sh(NA), NA_real_); expect_equal(num(NA), "–")
})

test_that("alpha colour follows Krippendorff (.800 / .667), on the shown value", {
  ca <- jellyqda:::.ic_class_alpha
  expect_equal(ca(c(0.61, 0.664, 0.665, 0.667, 0.7, 0.794, 0.795, 0.8, 1, NA)),
               c("ic-lo", "ic-lo", "ic-mid", "ic-mid", "ic-mid", "ic-mid", "ic-hi", "ic-hi", "ic-hi", "ic-na"))
  # before 0.11.0.9001 alpha used the kappa colours: 0.65 was green
  expect_equal(jellyqda:::.ic_class(0.65), "ic-hi")
  expect_equal(ca(0.65), "ic-lo")
})

test_that("report values equal app values (no double rounding)", {
  # what the report does: read the logged value back and format it again
  num <- jellyqda:::.ic_num; rt <- jellyqda:::.ic_rating; sh <- jellyqda:::.ic_shown
  g <- expand.grid(a = 0:25, b = 0:12, c = 0:12, d = 0:25)
  s <- jellyqda:::.ic_stats(g$a, g$b, g$c, g$d)
  k <- s$kappa[!is.na(s$kappa)]
  logged <- jsonlite::fromJSON(jsonlite::toJSON(sh(k)))   # as stored in the audit trail
  expect_equal(num(logged), num(k))
  expect_equal(rt(logged), rt(k))
  p <- s$agreement
  logged_p <- jsonlite::fromJSON(jsonlite::toJSON(sh(100 * p, 1) / 100))
  expect_equal(num(100 * logged_p, 1), num(100 * p, 1))
  # the two real tables from the bug report
  k1 <- jellyqda:::.ic_stats(13, 2, 0, 2)$kappa      # app 0.60 moderate, report said substantial
  k2 <- jellyqda:::.ic_stats(8, 1, 0, 1)$kappa       # app 0.62, report said 0.61
  expect_equal(rt(sh(k1)), rt(k1)); expect_equal(num(sh(k2)), "0,62")
})
