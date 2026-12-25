# normanR development version

Changes relative to 1.8.79 (4fbb1ac).

## Data integrity

* **Ambiguous fields.** Extraction stops when a key occurs more than once
  in a record. Select a branch first, for example
  `extract_norman_fields(lapply(records, "[[", "Substance"), "Name")`.
* **Numeric precision.** JSON writers use `digits = NA` to avoid rounding
  small concentrations to zero.
* **File collisions.** Both splitters check group directory names for
  collisions within each input file before writing. Existing output from
  previous runs can still be replaced. Both functions warn if the output
  directory already contains JSON files. Obsolete groups are not deleted.
* **Row counts.** Non-scalar fields raise an error instead of expanding rows.
* **Skipped records.** Both splitters report the file and number of unmatched
  records omitted. A missing input file set raises an error.
* **CAS prefixes.** Only the supplied CAS_PREFIX lookahead uses Perl syntax.
  Other patterns retain R's default matching rules.
* **Empty input.** Extraction returns a zero-row data frame with the requested
  columns.

## Queries and documentation

* **API faults.** Single-page queries warn and preserve JSON Fault responses.
  All-page requests report a failure for the affected value instead of
  returning partial data. Other queries in the batch can still complete.
* **Documented features.** Use `fetch_norman(..., page = "all")` for EMPODAT
  JSON. The client checks page counters, total records and unique IDs.
  The combined result updates Show records and omits Show page.
  Optional `cache_dir` stores JSON results in RDS files until explicitly
  refreshed with `refresh = TRUE`. XML caching still follows HTTP headers.
  Both options are off by default. Examples now use exported names and
  access results by query value.
* **Repeated queries.** Results retain input order and multiplicity.
  Use positional indexing to distinguish repeated names.

## Verification in the development copy

* Replayed the archived Wüeri responses offline. The substance, retrieval
  and record tables matched the originals, including 78 numeric results
  and 54 below LOQ. Both partitions preserved all 132 IDs exactly once.
* A simulated three-page response reproduced the 132 original records.
  Replaying the archived page 5 failure for CAS 104-40-5 produced a warning
  and an error result for that query. The next query returned 1,765 records.
* A local HTTP server with Cache-Control max-age=300 received one GET for
  two identical requests.

## Live NORMAN verification, 24 December 2026

Installed the development copy in a temporary R library (httr2 1.3.0).

* EMPODAT ID range 100:20500 returned 20,000 and 159 records on pages
  1 and 2. The combined Data list from `page = "all"` was identical to
  the concatenated separate responses, including order and all fields.
  All 20,159 IDs were unique and within range. This checks the API's
  reported count, not the presence of every integer in the interval.
* For 54712:54755, all-page mode returned the same 44 records as the
  default call. The live Wüeri demonstration reproduced all eight CSV
  tables from 16 November 2026, including the 132 measurement records.
* ID 100, page 2 returned a JSON Fault with a warning. For CAS 104-40-5,
  page 5 returned HTML. A direct HTTP request independent of normanR
  confirmed HTTP 200 with PHP warnings from EMPODAT instead of valid JSON.
* Before the RDS change, repeated EMPODAT (ID 100, page 1) and SusDat (CAS 298-46-4) calls
  produced no disk cache files. The tested responses supplied none of
  Cache-Control, ETag, Last-Modified or Expires. Reuse was not demonstrated
  for those endpoints.

## JSON cache verification, 24 December 2026

* Four live HTTP requests returned SusDat CAS 298-46-4, EMPODAT ID 100
  (page 1) and EMPODAT IDs 100:20500 (two pages, 20,159 records).
  The client wrote three RDS files, including one combined result.
* A fresh R process with HTTP calls blocked reproduced all three results
  exactly (`identical()`, zero calls to `httr2::req_perform()`).
  Refreshing the first two queries in another process made two HTTP calls.
* The live Fault for ID 100 on page 2 created no cache entry.
  A mocked failed refresh also preserved the previous valid result.
