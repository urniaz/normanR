#' Fetch Multiple Datasets from Norman API
#'
#' This function interacts with the Norman Network Database System (NDS) API. It allows
#' the user to pass a vector of values (e.g., multiple CAS numbers or NSIDs). It iterates
#' through each value, performs the API request, and aggregates the results into a named 
#' list.
#'
#' @param module A character string specifying the database module.
#'   Allowed values:
#'   \itemize{
#'     \item \code{"susdat"} - Substance Database
#'     \item \code{"ecotox"} - Ecotoxicology Database
#'     \item \code{"empodat"} - EMPODAT Database
#'     \item \code{"passive"} - Passive Sampling Database
#'   }
#'
#' @param parameter A character string specifying the search parameter.
#'   The allowed parameters depend on the selected \code{module}:
#'   \itemize{
#'     \item For \code{module = "susdat"}: \code{"nsid"}, \code{"casrn"}, \code{"inchikey"}
#'     \item For \code{module = "ecotox"}: \code{"nsid"}, \code{"casrn"}, \code{"inchikey"}
#'     \item For \code{module = "empodat"}: \code{"nsid"}, \code{"casrn"}, \code{"inchikey"}, \code{"country"}, \code{"matrix"}, \code{"id"}
#'     \item For \code{module = "passive"}: \code{"nsid"}, \code{"casrn"}, \code{"inchikey"}, \code{"country"}, \code{"matrix"}
#'   }
#'   \strong{Parameter Descriptions:}
#'   \itemize{
#'     \item \code{nsid}: Norman SusDat ID (e.g., "NS00001027" or "1027")
#'     \item \code{casrn}: CAS Registry Number (e.g., "1490-04-6")
#'     \item \code{inchikey}: International Chemical Identifier Key (e.g., "NOOLISFMXDJSKH-UHFFFAOYSA-N")
#'     \item \code{country}: Country Alpha-2 code (e.g., "SK")
#'     \item \code{matrix}: Ecosystem/matrix ID (e.g., "3")
#'     \item \code{id}: Empodat ID or range (e.g., "100" or "100:150")
#'   }
#'
#' @param values A character or numeric value corresponding to the chosen \code{parameter}.
#'
#' @param page (Optional) Integer or character. The page number for pagination.
#'   Use `"all"` for all pages of an EMPODAT JSON query. The combined
#'   record count and unique IDs must agree with the reported total.
#'   If \code{NULL} (default), the page segment is omitted from the URL.
#'
#' @param format A character string specifying the output format.
#'   Allowed values: \code{"json"}, \code{"xml"}. Defaults to \code{"json"}.
#'
#' @param cache_dir Optional trusted directory for local results. Successful
#'   JSON queries are saved as RDS files and reused without expiry. For
#'   `page = "all"`, only the checked combined result is saved. XML uses
#'   the HTTP cache rules of `httr2::req_cache()`. Disabled by default.
#'   Unreadable RDS entries trigger a warning and a fresh request.
#'   A cache write failure warns without discarding the API result.
#' @param refresh If TRUE, bypass stored JSON results and replace them
#'   only after a successful query.
#' @param verbose Logical. Print progress messages if TRUE.
#'
#' @return A named list in input order. Repeated inputs retain separate positions.
#'   Each element contains parsed JSON, XML text or an error string. A single
#'   page Fault is returned with a warning. Failed all-page requests warn
#'   and return an error string for that value instead of partial records.
#'
#' @examples
#' \dontrun{
#'   # Define multiple CAS numbers
#'   cas_list <- c("3380-34-5", "1490-04-6")
#'   
#'   # Fetch data for all values
#'   results <- fetch_norman(
#'     module = "susdat",
#'     parameter = "casrn",
#'     values = cas_list
#'   )
#'   
#'   # Access specific result
#'   triclosan_data <- results[["3380-34-5"]]
#' }
#'
#' @export
fetch_norman <- function(module, parameter, values, page = NULL, format = "json",
                         verbose = TRUE, cache_dir = NULL, refresh = FALSE) {
  # --- 1. Initialize the batch ---
  all_pages <- identical(page, "all")
  if (all_pages && (module != "empodat" || format != "json")) {
    stop("Automatic pagination requires EMPODAT and JSON.")
  }

  aggregated_results <- stats::setNames(vector("list", length(values)), as.character(values))
  for (i in seq_along(values)) {
    current_value <- values[[i]]
    cache_file <- NULL

    # --- 2. Reuse a saved JSON result when available ---
    if (!is.null(cache_dir) && format == "json") {
      cache_file <- norman_cache_path(cache_dir, module, parameter, current_value, page)
      if (!refresh && file.exists(cache_file)) {
        cached <- tryCatch(readRDS(cache_file), error = function(e) {
          warning("Cannot read cache for '", current_value, "'. Fetching again. ", e$message)
          return(NULL)
        })
        if (!is.null(cached)) {
          if (verbose) message("Reading cached data for ", parameter, ": ", current_value)
          aggregated_results[[i]] <- cached
          next
        }
      }
    }

    # --- 3. Retrieve each value independently ---
    if (verbose) message("Fetching data for ", parameter, ": ", current_value, "...")
    result <- tryCatch({
      if (all_pages) {
        get_norman_empodat_batch_data(parameter = parameter, values = current_value)[[1]]
      } else {
        get_norman_data(
          module = module,
          parameter = parameter,
          value = current_value,
          page = page,
          format = format,
          cache_dir = if (format == "xml") cache_dir
        )
      }
    }, error = function(e) {
      warning("Failed to retrieve data for '", current_value, "': ", e$message)
      return(paste("Error:", e$message))
    })

    aggregated_results[i] <- list(result)
    if (is.list(result) && !is.null(result[["Fault"]])) {
      warning("NORMAN API returned a Fault for ", parameter, " = ", current_value)
    } else if (!is.null(cache_file) && is.list(result) && length(result)) {
      # Keep the previous copy until the new result has been written.
      temp_file <- tempfile(tmpdir = cache_dir)
      tryCatch({
        if (!dir.exists(cache_dir)) dir.create(cache_dir, recursive = TRUE)
        saveRDS(result, temp_file)
        if (!file.rename(temp_file, cache_file)) unlink(temp_file)
      }, error = function(e) {
        unlink(temp_file)
        warning("Cannot write cache for '", current_value, "': ", e$message)
      })
    }
  }

  if (verbose) message("Batch request completed.")
  return(aggregated_results)
}

# Preserve the original cache filenames across package updates.
norman_cache_path <- function(cache_dir, module, parameter, value, page) {
  key <- jsonlite::toJSON(list(module, parameter, as.character(value), page, "json"),
                          auto_unbox = TRUE, null = "null")
  filename <- paste(as.character(charToRaw(enc2utf8(key))), collapse = "")
  return(file.path(cache_dir, paste0(filename, ".rds")))
}
