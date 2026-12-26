# make_irr_fixture.R -- kappa and alpha, calculated by another program: the R package irr
#
# Writes tests/testthat/fixtures/irr-agreement.csv. The test
# tests/testthat/test-intercoder-irr.R compares jellyqda with this table, so
# neither the tests nor jellyqda need irr. Nothing here uses code of jellyqda.
#
# Run it from the root of the repository, only to add tables or for a new irr:
#   Rscript data-raw/make_irr_fixture.R
#
# Each row is one table of two coders and one code:
#   both, only_a, only_b, neither   number of units
#   kappa   irr::kappa2()           Cohen's kappa, unweighted
#   alpha   irr::kripp.alpha()      Krippendorff's alpha, nominal
#   agree   irr::agree()            percent agreement
# The table was made with irr 0.85.

library(irr)
set.seed(1)

random_tables <- function(amount, both, only, neither) {
  data.frame(both = sample(both, amount, TRUE), only_a = sample(only, amount, TRUE),
             only_b = sample(only, amount, TRUE), neither = sample(neither, amount, TRUE))
}
tables <- rbind(
  data.frame(both    = c(1, 20, 37,  1, 4, 0,  0, 10, 5),
             only_a  = c(1,  5, 25,  1, 0, 5,  0,  0, 5),
             only_b  = c(3, 10, 17, 14, 0, 5,  0,  0, 0),
             neither = c(5, 15, 27, 13, 6, 0, 10,  0, 0)),
  random_tables(100, 0:25, 0:12, 0:25),       # ordinary codes
  random_tables(50, 0:3, 0:3, 80:300),        # rare codes, many units
  random_tables(25, 0:3, 5:20, 0:3)           # less agreement than by chance
)

agreement_by_irr <- function(counts) {
  coder_a <- rep(c(1, 1, 0, 0), counts)
  coder_b <- rep(c(1, 0, 1, 0), counts)
  # irr warns when it cannot calculate the standard error; only the value counts
  suppressWarnings(c(
    kappa = kappa2(cbind(coder_a, coder_b))$value,
    alpha = kripp.alpha(rbind(coder_a, coder_b), "nominal")$value,
    agree = agree(cbind(coder_a, coder_b))$value
  ))
}
result <- t(apply(tables, 1, agreement_by_irr))
result[!is.finite(result)] <- NA

file <- file("tests/testthat/fixtures/irr-agreement.csv", open = "wb")   # LF on every system
write.csv(cbind(tables, format(as.data.frame(result), digits = 15, trim = TRUE)),
          file, row.names = FALSE, quote = FALSE)
close(file)
