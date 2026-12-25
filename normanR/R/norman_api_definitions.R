# Shared by the public dictionary and request validation.
module_parameters <- list(
  susdat   = c("nsid", "casrn", "inchikey"),
  ecotox   = c("nsid", "casrn", "inchikey"),
  empodat  = c("nsid", "casrn", "inchikey", "country", "matrix", "id"),
  passive  = c("nsid", "casrn", "inchikey", "country", "matrix")
)

#' Norman API Definitions (Dictionary)
#'
#' This function provides the norman API definitions. It assigns a list structure
#' that acts as a dictionary, allowing for auto-completion (Intellisense) in 
#' RStudio when accessing modules and parameters.
#'
#' @param path A character string specifying the path to the JSON file.
#'   If NULL, it attempts to locate 'api_definitions.json' within the package's
#'   'extdata' directory.
#'
#' @return The default dictionary contains four sections:
#' \itemize{
#'   \item \code{modules}: Module descriptions mapped to API codes.
#'   \item \code{parameters}: Parameter descriptions mapped to API keys.
#'   \item \code{allowed_parameters}: Valid parameter codes for each module.
#'   \item \code{patterns}: A collection of common regular expression patterns used for splitting or filtering data 
#' }
#' 
#' @examples
#' \dontrun{
#'   # 1. Load the definitions
#'   defs <- norman_api_definitions()
#'
#'   # 2. Access available modules (RStudio will trigger auto-complete after $)
#'   # defs$modules$Substance
#'   # defs$allowed_parameters$empodat
#'
#'   # 3. Access parameter descriptions
#'   # defs$parameters$`Country Alpha-2 code`
#' }
#'
#' @export
norman_api_definitions <- function(path = NULL) {
  
  # If path is not provided, look in the installed package directory
  use_default <- is.null(path)
  if (use_default) {
    # Assuming the file is stored in inst/extdata/ inside the package
    path <- system.file("extdata", "api_definitions.json", package = "normanR")
    
    # Fallback if file is not found (e.g., during development without install)
    if (path == "") {
      stop("The file 'api_definitions.json' could not be found in the package.")
    }
  }
  
  # Load the JSON file
  if (!file.exists(path)) {
    stop(paste("File not found at:", path))
  }
  
  data <- jsonlite::fromJSON(path, simplifyVector = TRUE)
  
  if (use_default) {
    data$allowed_parameters <- module_parameters
  }
  return(data)
}
