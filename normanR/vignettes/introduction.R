## ----include = FALSE----------------------------------------------------------
knitr::opts_chunk_set(
  collapse = TRUE,
  comment = "#>",
  eval = FALSE
)


## -----------------------------------------------------------------------------
library(normanR)

# Fetch substance data by CAS number
data_cas <- fetch_norman(
  module = "susdat",
  parameter = "casrn",
  values = "1490-04-6",
  format = "json"
)

data_cas[["1490-04-6"]][["Compound name"]]


