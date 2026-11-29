# REFI-QDA export: every reference points to something that exists
# (R/export_qdpx.R). A case with whole documents only used to get a
# <SelectionRef> to nothing, a case with passages only a <SourceRef> to nothing.

test_that("cases: SourceRef / SelectionRef only where there are members, every targetGUID exists", {
  skip_if_not_installed("xml2")
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(c(ext("interview_01.txt"), ext("interview_02.md")))
  qda_case_add("Docs only", sources = 1:2)
  qda_case_add("Passage only")
  qda_case_assign("Passage only", source = 1, start = 5L, end = 20L)
  qda_memo_add("doc memo", source = 1)
  f <- qda_export_qdpx(file.path(tempdir(), "refs.qdpx"))
  d <- tempfile(); utils::unzip(f, exdir = d)
  x <- xml2::read_xml(file.path(d, "project.qde")); ns <- c(q = "urn:QDA-XML:project:1.0")
  case <- function(n) xml2::xml_find_first(x, sprintf("//q:Case[@name='%s']", n), ns)
  expect_length(xml2::xml_find_all(case("Docs only"), "q:SourceRef", ns), 2)
  expect_length(xml2::xml_find_all(case("Docs only"), "q:SelectionRef", ns), 0)
  expect_length(xml2::xml_find_all(case("Passage only"), "q:SourceRef", ns), 0)
  expect_length(xml2::xml_find_all(case("Passage only"), "q:SelectionRef", ns), 1)
  guids <- xml2::xml_attr(xml2::xml_find_all(x, "//q:*[@guid]", ns), "guid")
  targets <- xml2::xml_attr(xml2::xml_find_all(x, "//q:*[@targetGUID]", ns), "targetGUID")
  expect_equal(setdiff(targets, guids), character())
})

test_that(".qdpx_guid(): no ids, no GUIDs", {
  expect_identical(jellyqda:::.qdpx_guid("p", "casepart", integer()), character())
  expect_length(jellyqda:::.qdpx_guid("p", "casepart", 1:3), 3)
})
