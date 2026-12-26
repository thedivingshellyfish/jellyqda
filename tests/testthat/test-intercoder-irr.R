# Kappa and alpha against another program: the R package irr (VALIDITY.md, VF-4)
#
# fixtures/irr-agreement.csv holds 2x2 tables and the values irr gives for them,
# written by data-raw/make_irr_fixture.R. irr itself is not needed here.

irr_values <- function() {
  read.csv(test_path("fixtures", "irr-agreement.csv"))
}

test_that("kappa, alpha and percent agreement equal those of the package irr", {
  irr <- irr_values()
  expect_gt(nrow(irr), 150)
  ours <- jellyqda:::.ic_stats(irr$both, irr$only_a, irr$only_b, irr$neither)
  defined <- !is.na(ours$kappa)
  expect_lt(max(abs(ours$kappa - irr$kappa)[defined]), 1e-12)
  expect_lt(max(abs(ours$alpha - irr$alpha)[defined]), 1e-12)
  expect_lt(max(abs(ours$agreement - irr$agree / 100)), 1e-12)
})

test_that("the values shown are those of irr, rounded", {
  irr <- irr_values()
  shown <- jellyqda:::.ic_exact(irr$both, irr$only_a, irr$only_b, irr$neither)
  defined <- !is.na(shown$kappa)
  # half a unit of the last place, plus a little for values ending in 5
  expect_lte(max(abs(shown$kappa - irr$kappa)[defined]), 0.005 + 1e-9)
  expect_lte(max(abs(shown$alpha - irr$alpha)[defined]), 0.005 + 1e-9)
  expect_lte(max(abs(100 * shown$agreement - irr$agree)), 0.05 + 1e-9)
})

test_that("only one value in the whole table: no kappa and no alpha, unlike irr", {
  # nobody, or both everywhere, used the code. irr gives no kappa either, but
  # alpha = 1; jellyqda shows a dash, because chance agreement is already 1
  irr <- irr_values()
  constant <- irr$only_a + irr$only_b == 0 & (irr$both == 0 | irr$neither == 0)
  expect_true(any(constant))
  ours <- jellyqda:::.ic_stats(irr$both, irr$only_a, irr$only_b, irr$neither)
  expect_identical(is.na(ours$kappa), constant)
  expect_identical(is.na(ours$alpha), constant)
  expect_identical(is.na(irr$kappa), constant)
  expect_true(all(irr$alpha[constant] == 1))
})
