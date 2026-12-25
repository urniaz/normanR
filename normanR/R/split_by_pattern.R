#' Split JSON Files Based on Partial Key Values (Pattern Matching)
#' 
#' This function scans a source directory for JSON files, loads them, and splits 
#' each file into multiple smaller JSON files based on the partial key values
#' (pattern matching) of a specified key. Each unique value results in a separate file.
#'
#' @param input_dir Character. Path to the folder containing source JSON files.
#' @param output_dir Character. Path to the folder where output files will be saved.
#' @param split_key Character. The JSON key to inspect (e.g., "Sampling date").
#' @param pattern Character. A regular expression using R's default syntax.
#'   The supplied CAS_PREFIX pattern uses Perl syntax for its lookahead.
#'   If NULL, split by full value.
#' @param data_path Character. The element in the JSON containing the records list.
#' 
#' @return Logical. Returns TRUE if the operation completes successfully.
#'
#' @details The key is read from the record first, then from the first
#' matching child one level below it. Files retain the source filename in
#' a subdirectory per group. Use an empty output directory to avoid mixing
#' results from different runs. Old groups are not removed.
#' Unmatched records are omitted with a warning. A directory name collision
#' between groups in one file stops the split before writing those groups.
#' @export
split_by_pattern <- function(input_dir, output_dir, split_key, pattern = NULL, data_path = NULL) {
  # --- 1. Check input files and previous output ---
  file_list <- list.files(input_dir, pattern = "[.]json$", full.names = TRUE)
  if (!length(file_list)) {
    stop("No JSON files found in the specified input directory.")
  }
  if (length(list.files(output_dir, pattern = "[.]json$", recursive = TRUE))) {
    warning("Output directory contains JSON files. Old groups may remain after splitting.")
  }

  # Match the original lookup order without descending into unrelated metadata.
  get_refined_value <- function(record) {
    if (!split_key %in% names(record)) {
      for (child in record) {
        if (is.list(child) && split_key %in% names(child)) {
          record <- child
          break
        }
      }
    }
    return(scalar_field(record[[split_key]], split_key))
  }

  for (file_path in file_list) {
    # --- 2. Read records and identify groups ---
    records <- jsonlite::fromJSON(file_path, simplifyVector = FALSE)
    if (!is.null(data_path)) records <- records[[data_path]]
    if (!is.list(records)) stop("Expected a list of records in ", basename(file_path))

    key_values <- vapply(records, get_refined_value, character(1))
    if (!is.null(pattern)) {
      # Only the dictionary's CAS_PREFIX expression requires lookahead.
      use_perl <- identical(pattern, "^[0-9]+(?=-)")
      matches <- regexpr(pattern, key_values, perl = use_perl)
      matched <- !is.na(matches) & matches > 0
      key_values[matched] <- regmatches(key_values, matches)
      key_values[!matched] <- NA_character_
    }

    unmatched <- is.na(key_values) | !nzchar(key_values)
    if (any(unmatched)) {
      warning(basename(file_path), ": skipping ", sum(unmatched), " unmatched records.")
    }
    unique_groups <- unique(key_values[!unmatched])
    folders <- gsub("[^[:alnum:]]", "_", unique_groups)
    if (anyDuplicated(tolower(folders))) {
      stop("Distinct groups map to the same directory in ", basename(file_path))
    }

    # --- 3. Save one file per group ---
    for (i in seq_along(unique_groups)) {
      folder <- file.path(output_dir, folders[i])
      if (!dir.exists(folder)) dir.create(folder, recursive = TRUE)
      subset_records <- records[which(key_values == unique_groups[i])]
      jsonlite::write_json(subset_records, file.path(folder, basename(file_path)),
                           digits = NA, auto_unbox = TRUE, pretty = TRUE)
    }
    message("Finished splitting ", basename(file_path), " into ", length(unique_groups), " files.")
  }
  return(TRUE)
}
