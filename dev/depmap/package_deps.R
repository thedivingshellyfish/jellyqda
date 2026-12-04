# jellyqda :: dev/depmap/package_deps.R -- dependency tree of jellyqda's Imports
#
#   Rscript dev/depmap/package_deps.R OUT.json
#
# Reads DESCRIPTION (Imports) and walks Depends, Imports and LinkingTo of the
# installed packages (the website workflow installs them all before this
# runs). Base R packages are left out. Writes
#   {"direct": [...], "packages": {"pkg": {"version": "...", "deps": [...]}}}
# for dev/depmap/build_depmap.py (--deps OUT.json).

args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 1) stop("usage: Rscript dev/depmap/package_deps.R OUT.json")

base_pkgs <- c("R", rownames(utils::installed.packages(priority = "base")))
ip <- utils::installed.packages(fields = c("Depends", "Imports", "LinkingTo"))
ip <- ip[!duplicated(ip[, "Package"]), , drop = FALSE]
rownames(ip) <- ip[, "Package"]

split_field <- function(x) {
  if (length(x) == 0 || is.na(x) || !nzchar(x)) return(character())
  x <- trimws(sub("\\(.*$", "", trimws(strsplit(gsub("\\s+", " ", x), ",")[[1]])))
  setdiff(x[nzchar(x)], base_pkgs)
}

direct <- split_field(read.dcf("DESCRIPTION", fields = "Imports")[1, 1])
packages <- list()
todo <- direct
while (length(todo)) {
  p <- todo[[1]]; todo <- todo[-1]
  if (!is.null(packages[[p]])) next
  if (!p %in% rownames(ip)) {
    warning("package not installed, left out of the tree: ", p)
    next
  }
  deps <- sort(unique(unlist(lapply(c("Depends", "Imports", "LinkingTo"),
                                    function(f) split_field(ip[p, f])))))
  packages[[p]] <- list(version = unname(ip[p, "Version"]), deps = I(deps))
  todo <- c(todo, setdiff(deps, names(packages)))
}

jsonlite::write_json(list(direct = I(direct), packages = packages[order(names(packages))]),
                     args[[1]], auto_unbox = TRUE, pretty = TRUE)
message(length(packages), " packages, ", length(packages) - length(direct), " of them indirect")
