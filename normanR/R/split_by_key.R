#' Split JSON Files Based on Unique Key Values
#'
#' This function scans a source directory for JSON files, loads them, and splits 
#' each file into multiple smaller JSON files based on the unique values of a 
#' specified key. Each unique value results in a separate file.
#'
#' @param input_dir Character. Path to the directory containing source JSON files.
#' @param output_dir Character. Path to the directory where split files will be saved.
#' @param split_key Character. The name of the key/field used to isolate unique values 
#'   (e.g., "Name of country" or "Sample matrix").
#' @param data_path Character. If the JSON has a nested structure (like Norman API), 
#'   provide the name of the element containing the list of records (e.g., "Data"). 
#'   Defaults to NULL (assumes the JSON is a top-level list).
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
split_by_key <- function(input_dir, output_dir, split_key, data_path = NULL) {
  return(split_by_pattern(
    input_dir = input_dir,
    output_dir = output_dir,
    split_key = split_key,
    data_path = data_path
  ))
}
