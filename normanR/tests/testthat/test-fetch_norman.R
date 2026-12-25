test_that("fetch_norman processes vector of values and handles errors gracefully", {
  
  # Mock get_norman_data to avoid real network API requests during testing
  mockery_get_norman_data <- function(module, parameter, value, page = NULL, format = "json", cache_dir = NULL) {
    if (value == "FAIL_VAL") {
      stop("API Request Failed: 404 Not Found")
    }
    list(Data = list(id = value, status = "ok"))
  }
  
  # Temporarily override get_norman_data inside test
  testthat::with_mocked_bindings(
    get_norman_data = mockery_get_norman_data,
    {
      values <- c("1490-04-6", "FAIL_VAL", "3380-34-5", "1490-04-6")
      
      # Suppress expected warnings from tryCatch for cleaner test output
      suppressWarnings({
        results <- fetch_norman(
          module = "susdat",
          parameter = "casrn",
          values = values,
          verbose = FALSE
        )
      })
      
      # 1. Check returned structure
      expect_type(results, "list")
      expect_named(results, values)
      
      # 2. Check successful API call result
      expect_equal(results[["1490-04-6"]]$Data$id, "1490-04-6")
      
      # 3. Check error handling (should return string starting with 'Error:' instead of crashing)
      expect_type(results[["FAIL_VAL"]], "character")
      expect_true(grepl("^Error:", results[["FAIL_VAL"]]))
    }
  )
})

test_that("EMPODAT pagination rejects incomplete or duplicated measurements", {
  testthat::local_mocked_bindings(get_norman_data = function(module, parameter, value, page, ...) {
    if (value == "fault" && page == 2) return(list(Fault = "Invalid record number"))
    id <- if (value == "repeat") 1 else page
    list(`Total pages` = 2, `Total records` = 2, `Show records` = 1,
         Data = list(list(id = id)))
  })
  fetch <- function(x) fetch_norman("empodat", "id", x, page = "all", verbose = FALSE)[[1]]
  result <- fetch("1:2")
  expect_equal(result[["Show records"]], 2)
  expect_equal(result$Data[[2]]$id, 2)
  expect_warning(failed <- fetch("fault"), "Fault on page 2")
  expect_match(failed, "^Error:")
  expect_warning(fetch("repeat"), "duplicate EMPODAT")
})

test_that("a cached query is reused until a successful refresh", {
  cache <- tempfile()
  calls <- 0L
  testthat::local_mocked_bindings(get_norman_data = function(...) {
    calls <<- calls + 1L
    if (calls == 2L) return(list(Fault = "Invalid record number"))
    list(version = calls)
  })
  fetch <- function(refresh = FALSE) {
    fetch_norman("susdat", "casrn", "298-46-4", cache_dir = cache,
                 refresh = refresh, verbose = FALSE)[[1]]
  }
  expect_equal(fetch()$version, 1L)
  expect_equal(fetch()$version, 1L)
  expect_warning(fetch(TRUE), "Fault")
  expect_equal(fetch()$version, 1L)
  expect_equal(fetch(TRUE)$version, 3L)
  expect_equal(fetch()$version, 3L)

  # A damaged entry must not interrupt the remaining queries.
  writeLines("invalid RDS", list.files(cache, full.names = TRUE))
  expect_warning(batch <- fetch_norman("susdat", "casrn", c("298-46-4", "15307-86-5"),
                                       cache_dir = cache, verbose = FALSE), "Cannot read cache")
  expect_equal(vapply(batch, function(x) x$version, integer(1), USE.NAMES = FALSE), 4:5)
})
