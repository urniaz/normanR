#' Extract Specific Fields from Nested Norman List
#'
#' This function iterates through a list of nested data (e.g., from the Norman API)
#' and extracts values for specific field names provided by the user.
#' It uses a recursive search to find the fields, meaning the user does not need
#' to know the full path (e.g., just "City" instead of "Data source$Organisation$City").
#'
#' @param data_list A list of lists (the standard output from JSON parsing).
#' @param field_names A character vector of field names to extract (e.g., c("E-mail", "City")).
#'
#' @return A data.frame where columns are the requested fields and rows correspond
#'   to the items in the input list. Missing values are filled with NA.
#'
#' @details Each field must identify a single scalar per record. If a name
#' occurs in several branches, first select the branch of interest.
#' @examples
#' records <- list(list(id = "1", Substance = list(Name = "Menthol")))
#' extract_norman_fields(records, c("id", "Name"))
#' @export
extract_norman_fields <- function(data_list, field_names) {
  # Build one column per field to keep one row per record.
  columns <- lapply(field_names, function(key) {
    vapply(data_list, field_value, character(1), key = key, USE.NAMES = FALSE)
  })
  names(columns) <- field_names
  return(as.data.frame(columns, stringsAsFactors = FALSE))
}

field_value <- function(record, key) {
  find_matches <- function(node) {
    found <- node[which(names(node) == key)]
    for (child in node) {
      if (is.list(child)) found <- c(found, find_matches(child))
    }
    return(found)
  }
  matches <- find_matches(record)
  if (length(matches) > 1L) {
    stop("Ambiguous field '", key, "'. Select the relevant branch first.")
  }
  if (!length(matches)) return(NA_character_)
  return(scalar_field(matches[[1]], key))
}

scalar_field <- function(value, key) {
  if (!length(value)) return(NA_character_)
  if (is.list(value) || length(value) != 1L) {
    stop("Expected a single value for field '", key, "'.")
  }
  return(as.character(value))
}
