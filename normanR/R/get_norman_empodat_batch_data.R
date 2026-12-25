#' Batch Retrieve and Paginate Norman Empodat Database
#'
#' This function extends \code{get_norman_data} by supporting multiple search values
#' and automatic pagination for the 'empodat' module.
#'
#' @param parameter A character string (e.g., "nsid", "casrn").
#' @param values A character vector of values to search for (e.g., c("3380-34-5", "50-00-0")).
#' @param saveToDir = when NULL files are not saved, when directory the files are saved as "values.json" file name
#' @param dropMemory when true, it clears memory buffer after every loop, data will not be accessible from memory 
#'    (json$Data is NULL)
#'
#' @return A consolidated list containing all records retrieved across all 
#'   values and pages.
#'
get_norman_empodat_batch_data <- function(parameter, values, saveToDir = NULL,
                                          dropMemory = FALSE) {
  final_results <- stats::setNames(vector("list", length(values)), as.character(values))
  if (!is.null(saveToDir) && !dir.exists(saveToDir)) dir.create(saveToDir, recursive = TRUE)

  for (i in seq_along(values)) {
    current_value <- values[[i]]

    # --- 1. Check each response before combining pages ---
    read_page <- function(page_number) {
      page_resp <- tryCatch(
        get_norman_data(
          module = "empodat",
          parameter = parameter,
          value = current_value,
          page = page_number,
          format = "json"
        ),
        error = function(e) stop("Page ", page_number, ": ", conditionMessage(e))
      )
      if (!is.null(page_resp[["Fault"]])) stop("API Fault on page ", page_number)
      if (!is.list(page_resp$Data) || !isTRUE(as.numeric(page_resp[["Show records"]]) == length(page_resp$Data))) {
        stop("Invalid record count on page ", page_number)
      }
      if (!is.null(page_resp[["Show page"]]) && !isTRUE(as.numeric(page_resp[["Show page"]]) == page_number)) {
        stop("Unexpected page returned for page ", page_number)
      }
      return(page_resp)
    }

    initial_resp <- read_page(1L)
    total_records <- as.numeric(initial_resp[["Total records"]])
    total_pages <- initial_resp[["Total pages"]]
    total_pages <- if (is.null(total_pages)) 1L else as.numeric(total_pages)
    if (!isTRUE(is.finite(total_pages) & total_pages >= 1 & total_pages == floor(total_pages))) {
      stop("Invalid page count.")
    }

    # --- 2. Collect pages in the order reported by EMPODAT ---
    pages <- vector("list", total_pages)
    pages[[1]] <- initial_resp$Data
    if (total_pages > 1) {
      for (page_number in 2:total_pages) {
        page_resp <- read_page(page_number)
        if (!isTRUE(as.numeric(page_resp[["Total records"]]) == total_records) ||
            !isTRUE(as.numeric(page_resp[["Total pages"]]) == total_pages)) {
          stop("EMPODAT totals changed on page ", page_number)
        }
        pages[[page_number]] <- page_resp$Data
      }
    }

    # --- 3. Verify the complete set of measurement IDs ---
    records <- do.call(c, pages)
    if (!isTRUE(length(records) == total_records)) stop("Incomplete EMPODAT result.")
    ids <- vapply(records, function(r) as.character(r[["id"]]), character(1))
    if (anyNA(ids) || any(!nzchar(ids)) || anyDuplicated(ids)) {
      stop("Missing or duplicate EMPODAT IDs.")
    }

    initial_resp$Data <- records
    initial_resp[["Show records"]] <- length(records)
    initial_resp[["Show page"]] <- NULL
    if (!is.null(saveToDir)) {
      jsonlite::write_json(initial_resp, file.path(saveToDir, paste0(current_value, ".json")), digits = NA, pretty = TRUE)
    }
    if (dropMemory) initial_resp$Data <- NULL
    final_results[[i]] <- initial_resp
  }
  if (!is.null(saveToDir)) {
    jsonlite::write_json(final_results, file.path(saveToDir, "final_results.json"), digits = NA, pretty = TRUE)
  }
  return(final_results)
}
