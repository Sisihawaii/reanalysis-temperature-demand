# Preprocessing scripts (archived as run)

These scripts built the inputs that the analysis scripts in `code/` consume
(`data/ba_inputs/`, `data/shapefiles/`, `data/cells/`). They were written and
run between 2020 and 2022 for Roberts et al. (2022) and for the dissertation,
on several machines (a departmental server called *kaholo*, a Windows PC), and
are archived here **unchanged** for transparency. They therefore contain the
absolute paths of those machines (`~/Documents/BAs`,
`C:/Users/.../ElectricityProject`, `D:/MERRA2/Data`), use the retired
`rgdal`/`raster` stack, and several steps were run interactively. They are a
record of how the inputs were made, not a push-button pipeline; the runnable,
path-parametrised analysis starts at `code/00_setup.R` from the archived
inputs. The only edited files are the two Python scripts in
`6_era5land_python/`, whose data directory now comes from `CH3_ERA5LAND_DIR`
(default `data/era5land/`); the coarsening script also re-coarsens files whose
input is newer than its output and lists only `.nc` files.

## Pipeline

| Stage | Script | Reads | Writes (→ where it lives in `data/`) | Notes |
|-------|--------|-------|--------------------------------------|-------|
| 1 | `1_downloads_and_shapefiles/1_Download.R` | — | NARR `air.2m.YYYY.nc` (NOAA PSL), EIA-930 bulk `EBA.zip` | HIFLD *Control Areas* shapefile and the SEDAC population grid are downloaded manually (links in the script) |
| 1 | `2_reprojSF.R` | HIFLD `Control_Areas.shp` | `Control_Areas_LCC.shp`, `sf_meta.tsv` | Drops AK/HI, reprojects to NARR's Lambert Conformal Conic |
| 1 | `2_matchIDs.R` | EIA-930 BA metadata, `sf_meta.tsv` | `eia_sf_match.tsv` (→ `ba_inputs/`) | Name matching plus two manual fixes |
| 1 | `2_mergeBAs.R` | `Control_Areas_LCC.shp` | `BA_SF/ids/*.RDS` (→ `ba_inputs/ids/`), aggregated 15/10/5-region shapefiles, `ercot.shp` | Greedy consolidation of overlapping control areas into 15 regions per interconnect (Roberts et al. 2022) |
| 1 | `1_reprojSF_all.R` | aggregated 15-region shapefiles, `ercot.shp` | lon/lat (WGS84) copies (→ `shapefiles/`) | Reprojection to the ERA5-Land grid CRS; the copies used by scripts 07b and 10–11 |
| 1 | `1_reprojSF_merra2.R` | same | MERRA2-CRS copies | Used by `2_temp_pop_merra2.R` |
| 2 | `2_demand/2. data_cleaning.R` | per-BA CSVs of *EIA_Cleaned_Hourly_Electricity_Demand_Data* v1.1 (Ruggles et al. 2020), `eia_sf_match.tsv`, `ids/` | `demand15e_new.RDS`, `demand15w_new.RDS` (→ `ba_inputs/`), `detz_ercot_new.RDS` | Sums `cleaned demand (MW)` over the constituent BAs of each region, assigns each region the time zone of its polygon centroid (`lutz`), builds local-time calendar fields and `trend` |
| 3 | `3_weather_to_ba/2_temp_pop.R` | NARR `air.2m.*.nc`, `uspop10.tif`, LCC shapefiles | `popweight.RDS` (→ `cells/narr_popweight.RDS`), `temp_by_cell.RDS` (→ `cells/narr_temp_by_cell.RDS`), `wdh_by_ba.RDS` | Population weights per cell: the SEDAC counts are summed over 32 × 32 blocks (about 0.27°) and interpolated bilinearly onto the weather grid (`projectRaster`), times the share of each cell inside the BA; 3-hourly NARR interpolated to hourly per cell with a cubic spline (`zoo::na.spline`), but stored one hour late (see *Known gaps*); CDH/HDH per cell; population-weighted mean per BA-hour |
| 3 | `2_temp_pop_kaholo.R` | daily ERA5-Land 2 m temperature files from the CDS, `uspop10.tif`, lon/lat shapefiles; NARR `temp_by_cell.RDS` | ERA5-Land `popweight.RDS`, `temp_by_cell1/2.RDS`, `clima_avg.RDS`, `wdh_clim.RDS`; `wdh_clim_narr.RDS` | Same as above for ERA5-Land, adding the 2016–2018 cell-level climate norms (`climH`, `climC`); recomputes the NARR BA series with the norms |
| 3 | `2_temp_pop_merra2.R` | MERRA-2 hourly 2 m temperature (`T2M`) files from NASA GES DISC, `uspop10.tif`, MERRA2-CRS shapefiles | `popweight.RDS` (→ `cells/merra2_popweight.RDS`), `temp_by_cell.RDS` (→ `cells/merra2_temp_by_cell.RDS`), `clima_avg.RDS`, `wdh_clim.RDS` | Same for MERRA2 |
| 4 | `4_combine_demand_weather/3_regression.R` (lines 1–150) | `wdh_clim.RDS`, `wdh_clim_narr.RDS`, `demand15{e,w}_new.RDS` | `DWe15_era5.RDS`, `DWw15_era5.RDS`, `DWe15_narr.RDS`, `DWw15_narr.RDS` (→ `ba_inputs/`) | Merges demand and BA weather by UTC hour, keeps 2016–2018, adds `trend1`, `yhour`; the rest of the file is dissertation regressions (`functions.R` is its helper) |
| 4 | `3_combDW.R` | MERRA2 `wdh_clim.RDS`, `demand15{e,w}_new.RDS` | `DWe15_merra2.RDS`, `DWw15_merra2.RDS` | Same for MERRA2 |
| 4 | `6_ercot.R` (lines 1–75) | the three `wdh_clim` files, `detz_ercot_new.RDS` | `DWercot_merra2.RDS`, `DWercot_era5.RDS`, `DWercot_narr.RDS` | ERCOT, one file per product; the rest is dissertation analysis |
| 5 | `5_optimal_splines/3. trainBAs_new.R`, `0.4 trainallBAs_east.R` (+ `functions.R`, sourced as `Sisi/functions.R`) | Roberts et al. (2022) demand-weather data | `splines_opt_e.RDS`, `splines_opt_w.RDS`, `splines_east_opt.RDS` (→ `ba_inputs/`) | Leave-one-year-out cross-validation over a grid of hour-of-day and hour-of-year spline degrees of freedom, per BA (the `saveRDS` calls are commented out because the results were saved on kaholo) |
| 6 | `6_era5land_python/download_era5land.py` | Copernicus CDS API | `data/era5land/era5land_t2m_YYYY_MM.nc` | Monthly ERA5-Land hourly 2 m temperature, CONUS (24–50°N, 125–66°W), 2016–2018; needs `cdsapi` and `~/.cdsapirc` |
| 6 | `coarsen_era5land.py N` | the monthly files | `data/era5land/coarsened_Nx/` | Unweighted N×N block mean (`xarray.coarsen`), used with N = 3 and 5 by scripts 10 and 10b |

## Tested rebuilds from the raw sources

The scripts in `code/later_period/`, written in 2026 for the out-of-period
validation (2019–2020), run on the `data/` layout and repeat stages 2 and 3
for the BA-level series. Before building the later years, they rebuild the
analysis period and stop unless it matches the archived inputs (results in
`output/tables/later_demand_release_checks.csv` and
`later_weather_rebuild_validation.csv`):

- **Demand** (`2_build_demand.R`): summing `release_2019_Oct` of the cleaned
  EIA-930 data over the constituent BAs reproduces the demand of the analysis
  sample exactly, in all 815,165 BA-hours.
- **NARR** (`3_build_weather.R`): the raw `air.2m.2015–2018.nc` files, the
  archived cells and weights (`cells/narr_popweight.RDS`) and a cubic spline
  anchored at the analysis times reproduce the time-corrected NARR degree hours
  of the analysis sample in all 815,165 BA-hours, to 2e-14.
- **ERA5-Land** (`3_build_weather.R`): monthly files with weights built on
  their grid match the archived inputs within the tolerance of script 11.

They do not rebuild the cell-level files of `data/cells/`, the climate norms
(`climH`, `climC`) or the MERRA2 series for 2016–2018.

## Known gaps

- **The NARR series are stored one hour late.** NARR's 3-hourly analyses are
  valid at 00, 03, …, 21 UTC, but the hourly NARR series built here pass exactly
  through them at 01, 04, …, 22 UTC (in the BA files and in
  `cells/narr_temp_by_cell.RDS`), and they end at 22:00 UTC on 2018-12-31. The
  cause in the stage-3 time handling was not identified. `code/01_load_data.R`
  and `code/11_perturbation_analysis.R` move every NARR value one hour earlier,
  and `01_load_data.R` checks that all three products' hour-to-hour temperature
  changes then line up at lag 0. The evidence is in
  `output/tables/narr_timing_audit.csv` and, against a raw NARR file, in
  `output/tables/narr_timing_rawcheck.csv` (`code/audit/narr_timing_rawcheck.R`).
- **West BA 1 (El Paso Electric) is in the wrong time zone.** Stage 2 assigned
  it the time zone of its polygon centroid, which falls in Central time, but El
  Paso observes Mountain time. Its local-time columns are recomputed in
  `code/01_load_data.R` and in scripts 10–10c.

- The scripts that downloaded the ERA5-Land daily files and the MERRA-2 files
  used in stage 3 were not preserved. For MERRA-2, the surviving file for
  2016-01-01 records the collection (`M2I1NXASM`, v5.12.4) and the exact
  OPeNDAP subset request (see `data/README.md`). `download_era5land.py` retrieves the
  same product, variable, domain and period as monthly files. BA degree hours
  rebuilt from those files reproduce the archived ERA5-Land inputs for all 31
  BAs and every hour to within 0.021 degree-hours at the maximum and 0.0007 on
  average once the weights of both are rescaled to sum to one (next item;
  validation gate of `11_perturbation_analysis.R`, written to
  `perturbation_validation.csv`), and script `10c_native_control.R` shows that
  the held-out R² of demand models fitted on them differs from the archived
  inputs' by at most 0.0001.
- The stage-3 scripts aggregate with `sum(value * w)` over the cells that have
  data. ERA5-Land has no values over water, so for ERA5-Land the weights of the
  remaining cells sum to m < 1 in coastal BAs (0.952–1), and the archived
  ERA5-Land BA series (`temp`, `cdh_18`, `hdh_18`, `climH`, `climC`) are m times
  the population-weighted mean. `code/01_load_data.R` divides m out (it follows
  exactly from `cdh_18 - hdh_18 = temp - 18 m`), and scripts 10, 10b, 10c and 11
  rescale the weights directly. NARR and MERRA2 cover every cell (m = 1).
- `demand15{e,w}_new.RDS` depend on release v1.1 of the cleaned EIA-930 data,
  which is frozen on Zenodo (DOI 10.5281/zenodo.3690240; concept record 3517196
  lists the later versions); re-running stage 2 against a newer release or against the
  live EIA API will not reproduce the archived demand series exactly.
- The cell-level NARR and MERRA2 files (`data/cells/`, ≈5 GB) are not publicly
  archived; they are available from the author on request (SHA-256 checksums
  in `data/README.md`). The stage-3 scripts document how they were built from
  the NOAA and NASA files, but rebuilding them needs adapted paths and has not
  been tested.
