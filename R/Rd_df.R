#' Create a tabular representation of man file information
#'
#' Provides Rd index info with a few additional columns of information about
#' each exported object. Returns one record per documented object, even if
#' multiple objects alias to the same documentation file.
#'
#' @inheritParams as.package
#' @return A \code{data.frame} of documented object information with variables:
#' \describe{
#' \item{index}{A \code{numeric} index of documentation files associated with
#'   documentation objects}
#' \item{file}{A \code{character} filename of the Rd file in the
#'  "man" directory}
#' \item{filepath}{A \code{character} file path of the Rd file in the "man"
#'   directory}
#' \item{alias}{\code{character} object names which are aliases for the
#'   documentation in \code{filepath}}
#' \item{is_exported}{A \code{logical} indicator of whether the aliased object
#'   is exported from the package namespace}
#' \item{doctype}{A \code{character} representing the Rd docType field.}
#' }
#'
#' @examples
#' package_source_dir <- system.file("examplepkg", package = "covtracer")
#' Rd_df(package_source_dir)
#'
#' @export
Rd_df <- function(x) {
  x <- as.package(x)
  db <- read_Rd_db(x$path)
  # avoid OS-specific file sorting
  rd_names <- sort(names(db))
  db <- db[rd_names]
  exports <- parseNamespaceFile(basename(x$path), dirname(x$path))$exports
  # tryCatch in case package is not installed
  ns <- tryCatch(
    getNamespace(x$package),
    error = function(e) {
      NULL
    }
  )

  # as suggested in ?tools::Rd_db examples
  aliases <- lapply(db, .tools$.Rd_get_metadata, "alias")
  doctype <- vapply(db, function(i) {
    doctype <- attr(i, "meta")$docType
    if (length(doctype)) doctype else NA_character_
  }, character(1L))

  # avoid OS-specific file sorting
  aliases <- aliases[rd_names]
  doctype <- doctype[rd_names]

  naliases <- vapply(aliases, length, integer(1L))
  files <- rep(names(db), times = naliases)
  doctype <- rep(doctype, times = naliases)
  filepaths <- file.path(normalizePath(x$path), "man", files)
  aliases <- unlist(aliases, use.names = FALSE)
  is_traceable <- rep(NA, times = sum(naliases))

  if (!is.null(ns)) {
    traceable_aliases <- traceable_aliases(x$package, ns)
    is_traceable <- vlapply(
      aliases,
      is_alias_traceable,
      ns = ns,
      traceable_aliases = traceable_aliases
    )
  }

  data.frame(
    file = files %||% character(0L),
    filepath = filepaths %||% character(0L),
    alias = aliases %||% character(0L),
    is_exported = aliases %in% exports,
    is_traceable = is_traceable,
    doctype = doctype %||% character(0L),
    stringsAsFactors = FALSE
  )
}

#' Read package Rd database with package root context
#'
#' Ensures build-stage Rd macros (such as `\packageTitle`) resolve
#' `DESCRIPTION` relative to the target package directory rather than the
#' caller's working directory.
#'
#' @param path Path to the package root directory
#' @return A list of parsed Rd objects as returned by `tools::Rd_db`
#' @noRd
read_Rd_db <- function(path) {
  path <- normalizePath(path, mustWork = TRUE)

  old_macros_dir <- Sys.getenv("_R_RD_MACROS_PACKAGE_DIR_", unset = NA)
  on.exit(
    if (is.na(old_macros_dir)) {
      Sys.unsetenv("_R_RD_MACROS_PACKAGE_DIR_")
    } else {
      Sys.setenv("_R_RD_MACROS_PACKAGE_DIR_" = old_macros_dir)
    },
    add = TRUE
  )
  Sys.setenv("_R_RD_MACROS_PACKAGE_DIR_" = path)

  old_wd <- setwd(path)
  if (!is.null(old_wd)) {
    on.exit(setwd(old_wd), add = TRUE)
  }

  tools::Rd_db(dir = path)
}
