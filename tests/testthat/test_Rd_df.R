test_that("Rd_df can build a documentation data.frame from package path", {
  expect_silent(rddf <- Rd_df(system.file("examplepkg", package = "covtracer")))
  expect_true(any(rddf$is_exported))
  expect_true(any(!rddf$is_exported))
  expect_true(any(rddf$doctype == "class"))
  expect_true(any(rddf$doctype == "data"))
  expect_true(any(grepl("names,.*-method", rddf$alias)))
  expect_true(all(grepl("\\.Rd$", rddf$file)))
  expect_true(all(is.logical(rddf$is_traceable)))
})

test_that("Rd_df identifies S4 methods as traceable", {
  expect_silent(rddf <- Rd_df(system.file("examplepkg", package = "covtracer")))
  expect_false(anyNA(rddf$is_traceable))

  methods <- grepl("-method$", rddf$alias)
  expect_true(any(methods))
  expect_all_true(rddf$is_traceable[methods])
})

test_that("Rd_df properly identifies traceable objects", {
  expect_silent(rddf <- Rd_df(system.file("examplepkg", package = "covtracer")))
  traceability <- function(alias) {
    any(rddf$is_traceable[rddf$alias == alias])
  }

  # Data objects
  expect_true(traceability("rd_sampler"))
  expect_false(traceability("rd_data_sampler"))
  # R6
  expect_true(traceability("Accumulator"))
  # S4
  expect_true(traceability("S4Example-class"))
  # indirect S4
  methods_aliases <- c(
    "names,S4Example-method",
    "show,S4Example-method"
  )
  expect_all_true(methods_aliases %in% rddf$alias)
  expect_all_true(rddf$is_traceable[rddf$alias %in% methods_aliases])
})

test_that("Rd_df resolves build-stage Rd macros outside package directory", {
  pkg_dir <- tempfile("pkg_macros_")
  other_dir <- tempfile("other_wd_")
  dir.create(file.path(pkg_dir, "man"), recursive = TRUE)
  dir.create(other_dir, recursive = TRUE)

  old_wd <- setwd(other_dir)
  old_env <- Sys.getenv("_R_RD_MACROS_PACKAGE_DIR_", unset = NA)
  on.exit(
    {
      if (is.na(old_env)) {
        Sys.unsetenv("_R_RD_MACROS_PACKAGE_DIR_")
      } else {
        Sys.setenv("_R_RD_MACROS_PACKAGE_DIR_" = old_env)
      }
      setwd(old_wd)
      unlink(pkg_dir, recursive = TRUE)
      unlink(other_dir, recursive = TRUE)
    },
    add = TRUE
  )
  Sys.setenv("_R_RD_MACROS_PACKAGE_DIR_" = other_dir)

  writeLines(
    c(
      "Package: macrotestpkg",
      "Title: Macro Test Title",
      "Version: 0.1.0",
      "Description: Macro test description."
    ),
    file.path(pkg_dir, "DESCRIPTION")
  )
  writeLines(
    "exportPattern(\"^[[:alpha:]]+\")",
    file.path(pkg_dir, "NAMESPACE")
  )
  writeLines(
    c(
      "\\name{macrotestpkg-package}",
      "\\alias{macrotestpkg-package}",
      "\\docType{package}",
      "\\title{\\packageTitle{macrotestpkg}}",
      "\\description{\\packageDescription{macrotestpkg}}"
    ),
    file.path(pkg_dir, "man", "macrotestpkg-package.Rd")
  )

  expect_silent(rddf <- Rd_df(pkg_dir))
  expect_identical(rddf$alias, "macrotestpkg-package")
  expect_identical(rddf$file, "macrotestpkg-package.Rd")
  expect_identical(rddf$doctype, "package")
  expect_identical(normalizePath(getwd()), normalizePath(other_dir))
  expect_identical(Sys.getenv("_R_RD_MACROS_PACKAGE_DIR_"), other_dir)
})
