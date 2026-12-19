# jellyqda :: intercoder_stats.R -- agreement measures for two coders
#
# Pure functions, no database: the 2x2 table of one code (both / only A /
# only B / neither) -> percent agreement, Cohen's kappa, Brennan & Prediger's
# kappa, Krippendorff's alpha; rounding to the shown value; the verbal rating
# after Landis & Koch and the colours (kappa: Landis & Koch, alpha:
# Krippendorff); number formatting shared by the app
# (R/app_server_intercoder.R) and the report (R/report_intercoder.R).
#
# Overview of the intercoder files:
#   intercoder_stats.R    measures + rating + formatting (this file)
#   intercoder_data.R     reading both projects, matching documents/codes, units
#   intercoder_copy.R     qda_intercoder_copy()   blind copy for coder B
#   intercoder.R          qda_intercoder()        agreement per code + overall
#   intercoder_diff.R     qda_intercoder_diff()   disagreements
#   intercoder_adopt.R    qda_intercoder_adopt()  consensus: take over B's coding
#   app_server_intercoder.R / report_intercoder.R   app tab / report section

#' Agreement measures from a 2x2 table (two coders, code present/absent).
#' a = both coded, b = only A, c = only B, d = neither. The short names follow
#' the notation of the methods literature, so the formulas can be checked
#' against it (see READABILITY.md).
#' @param a,b,c,d counts per code (vectors of equal length)
#' @return list(agreement, expected, kappa, kappa_bp, alpha), unrounded
#' @noRd
.ic_stats <- function(a, b, c, d) {
  n <- a + b + c + d
  po <- ifelse(n > 0, (a + d) / n, NA_real_)
  pe <- ifelse(n > 0, ((a + b) * (a + c) + (c + d) * (b + d)) / n^2, NA_real_)
  # Cohen's kappa is undefined when chance agreement is 1 (a code that
  # nobody -- or everybody -- used): report NA instead of NaN / Inf
  kappa <- ifelse(!is.na(pe) & pe < 1, (po - pe) / (1 - pe), NA_real_)
  kappa_bp <- ifelse(n > 0, 2 * po - 1, NA_real_)   # Brennan & Prediger, 2 categories
  # Krippendorff's alpha, nominal, two coders, no missing values:
  # 2n pairable values; n1/n0 = how often "present"/"absent" was assigned
  m <- 2 * n; n1 <- 2 * a + b + c; n0 <- 2 * d + b + c
  # (undefined when only one value occurs at all, like Cohen's kappa)
  alpha <- ifelse(n > 0 & n1 > 0 & n0 > 0, 1 - (m - 1) * (b + c) / (n1 * n0), NA_real_)
  list(agreement = po, expected = pe, kappa = kappa, kappa_bp = kappa_bp, alpha = alpha)
}

# ---- rounding: rate what is shown ---------------------------------------
# Values are shown with two decimals (percent agreement: one decimal). The
# verbal rating, the colour, the audit trail and the HTML report all use
# *that* shown value, never the unrounded one, so that number, word and colour
# can never contradict each other, and the app and the report agree.
# Why: Landis & Koch (1977) define their bands on two-decimal values
# (0.00-0.20, 0.21-0.40, ...), Krippendorff (2004, p. 241) states his limits as
# .800 and .667 -- a reader checks the printed number against these limits.
# Before 0.11.0.9001 the rating used the unrounded value (kappa = 1148/5600
# = 0.205 was shown as "0.20" but rated "fair") and the report rounded twice
# (audit trail to three decimals, then to two: 0.6154 became 0.62 in the app
# but 0.61 in the report).
#
# The rounding is done here in plain R arithmetic, not by formatC()/sprintf():
# those leave it to the C library of the operating system, and the libraries
# disagree on values ending in 5. Found by CI: Windows (UCRT) printed 0.805,
# 0.405 and 0.665 as "0.80", "0.40", "0.66", Linux (glibc) as "0.81",
# "0.41", "0.67". So the same analysis could show different numbers on
# different computers. Now every system rounds the same way: half away from
# zero, as one rounds by hand (0.205 -> 0.21, 0.125 -> 0.13, -0.125 -> -0.13).

#' Value as shown, as a number: rounded to `digits` decimals, half away from zero,
#' the same on every operating system. -0.00 becomes 0.
#' The tiny tolerance (1e-9 on the scaled value) absorbs binary noise: 0.805
#' is stored as 0.80500000000000004885, 0.205 as 0.20499999999999998446, and
#' 0.205 * 100 gives 20.499999999999996 -- all of them are meant as "...5".
#' Where this is safe: kappa and alpha of one code are fractions of counts
#' with a denominator of at most n^2 (n = units), so a value that is truly not
#' a "...5" lies at least 1 / (2 n^2) away from it on the scaled axis: more
#' than 1e-9 for up to 22,000 units. That holds for the rows per code, but not
#' for the overall row, which pools units x codes (quickly more than 22,000),
#' and not for the mean kappa, a mean of fractions without such a bound. So
#' the values that are shown and logged come from .ic_exact() (exact rounding
#' of the fractions from the counts); .ic_shown() remains for values without
#' counts (mean kappa: no guarantee, a wrong digit needs a value within 1e-9
#' of a "...5") and to format values that are already rounded.
#' @param value numeric vector
#' @param digits number of decimals
#' @return numeric vector of the rounded values (NA stays NA)
#' @noRd
.ic_shown <- function(value, digits = 2) {
  value <- as.numeric(value)
  result <- rep(NA_real_, length(value))
  known <- !is.na(value)
  scaled <- abs(value[known]) * 10^digits
  result[known] <- sign(value[known]) * floor(scaled + 0.5 + 1e-9) / 10^digits
  result[known & result == 0] <- 0
  result
}

#' Round the fraction num / den to `digits` decimals, half away from zero, exactly:
#' floor(10^digits * |num| / |den| + 1/2) in whole numbers. num and den must be
#' whole numbers; doubles hold them exactly up to 2^53, so 2 * 10^digits * |num|
#' + |den| must stay below 2^53 -- for kappa and alpha (|num|, |den| <= n^2;
#' for alpha n1 + n0 = 2n, so n1 * n0 <= n^2; digits = 2) up to about 6.7 million
#' pooled units. Beyond that: .ic_shown() as fallback.
#' @return numeric vector; NA where a part is NA or den is 0
#' @noRd
.ic_round_frac <- function(num, den, digits = 2) {
  result <- rep(NA_real_, length(num))
  defined <- !is.na(num) & !is.na(den) & den != 0
  scale <- 2 * 10^digits
  too_big <- defined & (scale * abs(num) + abs(den) >= 2^53)
  exact <- defined & !too_big
  rounded <- (scale * abs(num[exact]) + abs(den[exact])) %/% (2 * abs(den[exact]))
  result[exact] <- sign(num[exact]) * sign(den[exact]) * rounded / 10^digits
  result[too_big] <- .ic_shown(num[too_big] / den[too_big], digits)
  result[defined & result == 0] <- 0
  result
}

#' The shown values of the measures, rounded exactly from the 2x2 counts:
#' kappa, Brennan & Prediger and alpha with two decimals, agreement as a
#' proportion with three decimals (= one decimal in percent). The same
#' formulas as .ic_stats(), written as fractions of whole numbers; NA where
#' .ic_stats() gives NA.
#' @param a,b,c,d counts per code, as in .ic_stats()
#' @return list(agreement, kappa, kappa_bp, alpha), already rounded
#' @noRd
.ic_exact <- function(a, b, c, d) {
  a <- as.numeric(a); b <- as.numeric(b); c <- as.numeric(c); d <- as.numeric(d)
  n <- a + b + c + d
  S <- (a + b) * (a + c) + (c + d) * (b + d)            # n^2 * expected agreement
  kappa_den <- ifelse(n > 0 & n^2 - S > 0, n^2 - S, NA_real_)
  m <- 2 * n; n1 <- 2 * a + b + c; n0 <- 2 * d + b + c
  alpha_den <- ifelse(n > 0 & n1 > 0 & n0 > 0, n1 * n0, NA_real_)
  n_or_na <- ifelse(n > 0, n, NA_real_)
  list(agreement = .ic_round_frac(a + d, n_or_na, 3),
       kappa = .ic_round_frac(n * (a + d) - S, kappa_den, 2),
       kappa_bp = .ic_round_frac(2 * (a + d) - n, n_or_na, 2),
       alpha = .ic_round_frac(n1 * n0 - (m - 1) * (b + c), alpha_den, 2))
}

#' Verbal rating of a kappa value after Landis & Koch (1977), applied to the
#' shown two-decimal value. The breaks lie halfway between two shown values
#' (0.20 | 0.21 -> 0.205), so binary representation cannot tip a value over.
#' @param kappa numeric vector
#' @return character vector of ratings in the UI language (NA for NA)
#' @noRd
.ic_rating <- function(kappa) {
  labels <- .t(c("schlecht", "etwas", "ausreichend", "mittelm\u00e4\u00dfig",
              "substanziell", "fast vollkommen"))
  shown <- .ic_shown(kappa)
  result <- rep(NA_character_, length(shown))
  known <- !is.na(shown)
  result[known] <- labels[findInterval(shown[known], c(-Inf, 0, 0.205, 0.405, 0.605, 0.805))]
  result
}

#' Number in the UI language (decimal comma in German); never "-0.00".
#' Formats the already rounded value from .ic_shown(), so formatC() never
#' meets a "...5" and the C library has nothing left to decide.
#' @param value numeric vector
#' @param digits number of decimals
#' @return character vector; a dash for NA
#' @noRd
.ic_num <- function(value, digits = 2) {
  shown <- .ic_shown(value, digits)
  formatted <- if (.lang() == "de") formatC(shown, format = "f", digits = digits, decimal.mark = ",")
         else formatC(shown, format = "f", digits = digits)
  ifelse(is.na(shown), "\u2013", formatted)
}

#' NA -> dash (for texts such as the rating).
#' @noRd
.ic_na <- function(value) ifelse(is.na(value), "\u2013", value)

#' CSS class for a kappa value (Landis & Koch, shown value): from 0.61
#' (substantial) high, from 0.41 (moderate) medium, else low.
#' @noRd
.ic_class <- function(kappa) {
  shown <- .ic_shown(kappa)
  ifelse(is.na(shown), "ic-na", ifelse(shown >= 0.605, "ic-hi", ifelse(shown >= 0.405, "ic-mid", "ic-lo")))
}

#' CSS class for Krippendorff's alpha. Krippendorff (2004, p. 241): rely on
#' variables with alpha >= .800; .667 <= alpha < .800 only for tentative
#' conclusions. His limits, not the kappa bands of Landis & Koch, apply to
#' alpha. On the shown two-decimal value: from 0.80 high, from 0.67 medium.
#' 0.67 rather than .667, because .667 is shown as "0.67": a reader sees 0.67
#' and must find the colour that belongs to it. This counts a true alpha of
#' .665 to .667 as tentative -- a difference smaller than the two decimals
#' shown, and the shown value is what goes into a thesis.
#' @noRd
.ic_class_alpha <- function(alpha) {
  shown <- .ic_shown(alpha)
  ifelse(is.na(shown), "ic-na", ifelse(shown >= 0.795, "ic-hi", ifelse(shown >= 0.665, "ic-mid", "ic-lo")))
}
