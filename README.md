# Chapter 3 Publication: How Reanalysis Temperature Choice Affects Hourly Electricity Demand Models

## Overview

This repository (<https://github.com/Sisihawaii/reanalysis-temperature-demand>) is the replication package for the journal-article version of Dissertation Chapter 3. `code/` holds the numbered analysis scripts that turn the BA-level inputs into every table, figure and number in the paper; `code/preprocessing/` archives the upstream scripts that built those inputs from public sources; `data/` receives the inputs, which are not tracked by git (the BA-level files are archived on Zenodo, the ERA5-Land files are re-downloadable, and the cell-level NARR/MERRA2 files used only by the perturbation analysis are available from the author). See *Replication package* below.

The paper compares air temperature from three reanalysis datasets (ERA5-Land, NARR, MERRA2) for modeling hourly electricity demand across the continental US, using the model from Roberts et al. (2022, *iScience*).

## Directory Structure

```
Chapter3_Publication/
├── README.md                  <- This file
├── CHANGELOG.md               <- Tracks all changes made
├── .gitignore                 <- Excludes data/, regenerable RDS intermediates, LaTeX build files
├── paper.tex, references.bib  <- Manuscript source (paper.pdf is the compiled version)
├── run_all.sh                 <- Runs the analysis scripts in order (`bash run_all.sh` or `bash run_all.sh all`)
├── code/                      <- Analysis scripts (numbered for run order)
│   ├── 00_setup.R             <- Configuration: all input/output paths, libraries, model formulas
│   ├── 00b_ba_mapping.R       <- BA identification table (new)
│   ├── 01_load_data.R         <- Load and validate all datasets
│   ├── 01b_align_samples.R    <- Align samples + load optimal splines (new)
│   ├── 01c_temp_comparison.R  <- Direct temperature comparison (new)
│   ├── 02_insample_r2.R       <- In-sample R² (replicates original)
│   ├── 02b_optimal_splines_comparison.R <- Optimal spline comparison (new)
│   ├── 03_cross_validation.R  <- Out-of-sample CV R² for ALL BAs (new)
│   ├── 04_diebold_mariano.R   <- Statistical comparison tests (new)
│   ├── 04b_dm_bandwidth_sensitivity.R <- HAC bandwidth sensitivity (new)
│   ├── 05_seasonal_analysis.R <- Seasonal held-out RMSE decomposition (new)
│   ├── 06_summary_tables.R    <- LaTeX-formatted tables for paper
│   ├── 07_publication_figures.R <- Publication-quality figures
│   ├── 07b_ba_map.R           <- BA maps: IDs and best dataset per BA
│   ├── 08_robustness.R        <- Robustness checks (new)
│   ├── 08b_extreme_temp.R     <- Extreme temperature analysis (new)
│   ├── 09_additional_figures.R <- Additional figures: dot-whisker, heatmaps, Taylor diagram (new)
│   ├── 10_coarsening_experiment.R <- Output-grid coarsening sensitivity (3x) (new)
│   ├── 10b_coarsen_merra2_res.R   <- 5x coarsening + combined results table (new)
│   ├── 10c_native_control.R       <- Native 0.1° ERA5-Land through same terra pipeline (new)
│   ├── 11_perturbation_analysis.R <- Model-implied temperature sensitivity (new)
│   ├── functions.R            <- Shared utility functions
│   └── preprocessing/         <- Upstream scripts that built the inputs, archived as run (see its README)
├── data/                      <- Inputs; git-ignored except data/README.md, which documents the layout
│   ├── ba_inputs/             <- BA-level demand-weather files, demand, splines, crosswalk, IDs (Zenodo, 110 MB)
│   ├── shapefiles/            <- 15-BA polygons, lon/lat (Zenodo, 32 MB)
│   ├── population/            <- SEDAC 2010 population grid (Zenodo, 83 MB)
│   ├── era5land/              <- 36 monthly ERA5-Land NetCDFs + coarsened copies (download script, 5.6 GB)
│   └── cells/                 <- NARR/MERRA2 cell-level temperatures (script 11 only, 5 GB, from the author)
└── output/
    ├── tables/                <- CSV and LaTeX tables (tracked)
    ├── figures/               <- PDF figures (tracked)
    ├── *.RDS                  <- Small result objects (tracked); large regenerable intermediates (ignored)
    └── intermediate/          <- Perturbation stage-1 intermediate (ignored)
```

## Replication package

| Component | Where | Size |
|-----------|-------|------|
| Analysis scripts (`code/`), archived preprocessing scripts (`code/preprocessing/`), manuscript, tables and figures | this repository | ≈ 20 MB |
| BA-level inputs (`data/ba_inputs/`), BA polygons (`data/shapefiles/`), population grid (`data/population/`) | Zenodo archive *[DOI to be added]* — unzip into `data/` | 235 MB (144 MB zipped) |
| ERA5-Land monthly NetCDFs and their coarsened copies (`data/era5land/`) | re-download with `code/preprocessing/6_era5land_python/` (Copernicus CDS account) | 5.6 GB |
| NARR and MERRA2 cell-level temperatures (`data/cells/`) | script 11 only; not publicly archived, available from the author on request (checksums and the original NASA request in `data/README.md`). `code/preprocessing/3_weather_to_ba/` documents how they were built from the NOAA and NASA files, but needs adapting to rerun | 5.1 GB |

With the repository and the Zenodo archive alone, scripts 00b–09 reproduce every table and figure except those of the coarsening experiment and the perturbation analysis. The coarsening scripts (10, 10b, 10c) additionally need `data/era5land/`; the perturbation script (11) needs `data/era5land/` and `data/cells/`. `data/README.md` documents the layout and provenance of each input file; `code/preprocessing/README.md` documents how the inputs were built.

### Paths and environment variables

All input paths are defined once in `code/00_setup.R` and default to the `data/` layout. Scripts can be run with `Rscript code/<script>.R` from any working directory, or `source()`d from R; outputs are written to `output/` next to `code/`.

| Variable | Default | Used by |
|----------|---------|---------|
| `CH3_ROOT` | directory containing `code/` (auto-detected) | all scripts |
| `CH3_DATA_DIR` | `<root>/data` | all scripts |
| `CH3_ERA5LAND_DIR` | `<data>/era5land` | 10c, 11 |
| `CH3_COARSEN3X_DIR`, `CH3_COARSEN5X_DIR` | `<era5land>/coarsened_3x`, `<era5land>/coarsened_5x` | 10, 10b |
| `CH3_CELL_DIR` | `<data>/cells` | 11 |
| `CH3_PERTURB_STAGE2_ONLY` | `0` | 11 (`1` reruns stage 2 from the saved intermediate) |

### Input file format

Each `DW*.RDS` file in `data/ba_inputs/` is a `data.table` with one row per BA-hour and columns: `sf_id` (BA identifier, 1–15), `demand` (hourly demand, MW), `hour`, `yhour` (hour of year), `year`, `month`, `weekdaynum`, `trend1` (linear trend), `cdh_18`, `hdh_18` (cooling/heating degree-hours at 18°C threshold), `climH`, `climC` (population-weighted interactions of each grid cell's 3-year average CDH/HDH with the current-hour degree hours), plus `temp` and UTC / local timestamps.

**Temperature-to-CDH/HDH pipeline** (`code/preprocessing/3_weather_to_ba/`):
1. Hourly grid-cell temperatures from each reanalysis product (NARR's 3-hourly values are spline-interpolated to hourly per cell)
2. CDH = max(T − 18, 0) and HDH = max(18 − T, 0) computed per grid cell per hour
3. Population weights from NASA SEDAC U.S. Census Grids (Summary File 1), 2010, at ~1 km resolution (DOI: 10.7927/H40Z716C), aggregated to match each product's grid
4. Population-weighted average CDH/HDH computed per BA per hour. ERA5-Land has no values over water; the archived ERA5-Land series drop those cells without rescaling the weights, which `01_load_data.R` corrects (see `data/README.md`)
5. Climatological norms (`climH`, `climC`) are population-weighted interactions of each grid cell's 3-year average (2016–2018) CDH/HDH with the current-hour degree hours, aggregated per BA

**Electricity demand:** EIA Form 930 hourly demand as screened and imputed in the *EIA_Cleaned_Hourly_Electricity_Demand_Data* release v1.1 (Ruggles et al. 2020, *Scientific Data*, DOI 10.1038/s41597-020-0483-x; data DOI 10.5281/zenodo.3690240), summed into 15 consolidated BAs per interconnect following the methodology in Roberts et al. (2022, *iScience*) (`code/preprocessing/2_demand/`).

### Package versions

The reported results were produced with R 4.5.2 and: `tidyverse` 2.0.0, `data.table` 1.17.8, `splines` (base), `lubridate` 1.9.4, `ggplot2` 4.0.0, `xtable` 1.8-4, `patchwork` 1.3.2, `sf` 1.0-21, `foreach` 1.5.2, `doParallel` 1.0.17, `gridExtra` 2.3; for scripts 10–11 also `terra` 1.8-60 and `ncdf4` 1.24.

### Verification

The package was last tested from scratch on 2026-10-29, after the ERA5-Land weight rescaling (`01_load_data.R`). The files that git would track were copied into an empty folder and every output, including `paper.pdf`, was deleted. The Zenodo archive was unzipped into `data/`, where all 32 SHA-256 checksums matched, and the ERA5-Land and cell-level files were linked in. Scripts 00b–11 then all ran without errors with no `CH3_*` environment variable set, and the paper compiled from the regenerated outputs without errors, warnings or missing files. The outputs in this repository are the ones regenerated in that test. The exception is scripts 01c, 02, 03, 05, 06, 07, 07b, 08b, 09 and 10b, which were rerun on 2026-10-30 after presentation-only changes: the dataset label, the layout of two tables and the bar colors of two figures. A file-by-file comparison confirmed that nothing else changed. Stage 2 of script 11 was rerun on 2026-11-02 to add the smearing check and a rounding note to the decomposition table's caption. Its other outputs are byte-identical, apart from the new `smear` column, the run timestamp in `perturbation_validation.csv` and the figure's embedded creation date.

Compared with the outputs from before the rescaling:

| Result | Files |
|--------|------:|
| Byte-identical | 19 |
| Equal up to floating-point rounding (largest relative difference 3e-11): the model-fit, Diebold-Mariano, seasonal, robustness, temperature-correlation and coarsening results | 22 |
| Identical except the embedded creation date (PDF figures) | 12 |
| Identical except the xtable date comment | 9 |
| Changed by the rescaling, as intended: ERA5-Land temperature levels (`temp_stats.csv`, `temp_bias.csv`, `temp_comparison.RDS`, `table_temp_summary.tex`, `fig1_temp_distribution.pdf`, `fig_temp_density.pdf`, `fig_temp_scatter_ba1.pdf`, `fig_taylor_diagram.pdf`); the extreme-temperature outputs (`extreme_temp_*`, `fig_extreme_temp_rmse.pdf`), where only the hour counts and RMSEs on either side of the 30°C cut-off and the quantile temperatures moved; and the eight perturbation outputs | 21 |
| New (`era5land_weight_mass.csv`, `perturbation_decomposition.csv`, `perturbation_decomposition_summary.csv`, `table_perturbation_decomposition.tex`) | 4 |

An earlier test of the version before the rescaling (2026-10-28) reproduced that version's outputs exactly (byte-identical, or identical except embedded dates), and a second copy with only the Zenodo archive in `data/` ran `bash run_all.sh` from another working directory and reproduced the same core outputs.

## Running Order

`bash run_all.sh` runs the core analysis (scripts 00b–09) in the order below; `bash run_all.sh all` adds the coarsening and perturbation scripts. Each script's console output goes to `logs/`, and the run stops at the first failure. `Rscript code/00_setup.R` on its own checks that the BA-level inputs are in place; every script sources it.

To run scripts one at a time, keep this order. Each script reads only outputs of scripts above it (`ALL_DATA` is `output/all_data_aligned.RDS` from 01b).

| Script | Reads outputs of | Time (min) | Peak RAM (GB) |
|--------|------------------|-----------:|--------------:|
| `00b_ba_mapping.R` | — | <1 | 0.2 |
| `01_load_data.R` | — | <1 | 0.8 |
| `01b_align_samples.R` | 01 | <1 | 1.7 |
| `01c_temp_comparison.R` | 01b | <1 | 1.3 |
| `02_insample_r2.R` | 01b | 2–3 | 2.2 |
| `02b_optimal_splines_comparison.R` | 01b, 02 | 56–120 | 11.2 |
| `03_cross_validation.R` | 01b, 02 | 4–6 | 1.8 |
| `04_diebold_mariano.R` | 01b | 8–11 | 2.4 |
| `04b_dm_bandwidth_sensitivity.R` | 01b | 1–2 | 2.0 |
| `05_seasonal_analysis.R` | 01b | 2–3 | 1.7 |
| `08_robustness.R` | 01b, 02 | 2–4 | 4.3 |
| `08b_extreme_temp.R` | 01b | 4 | 1.9 |
| `06_summary_tables.R` | 02, 03, 04, 05 | <1 | 0.2 |
| `07_publication_figures.R` | 01, 02, 04, 05 | <1 | 0.9 |
| `07b_ba_map.R` | 00b, 02 | <1 | 0.8 |
| `09_additional_figures.R` | 01c, 03, 05, 08 | <1 | 0.2 |
| `10c_native_control.R` | 01b | 40–83 | 15.1 |
| `10_coarsening_experiment.R` | 01b, 10c | 5 | 32.7 |
| `10b_coarsen_merra2_res.R` | 01b, 10, 10c | 4 | 13.7 |
| `11_perturbation_analysis.R` | 01, 01b | 75–113 | 29.1 |

Times and memory span the two clean-room tests described under *Verification* (Apple M1 Max, 10 cores, 64 GB RAM, R 4.5.2), so they are indicative. In the second test, a background system process used more than one core, which roughly doubled the time of the parallelized scripts (02b, 10c); peak RAM is the larger of the two runs. The core analysis takes 1.5–2.5 hours and needs about 12 GB of RAM. The coarsening and perturbation scripts need up to about 33 GB.

### Coarsening experiment (scripts 10, 10b, 10c)

These scripts need, beyond `ALL_DATA` from 01b: `data/shapefiles/`, `data/population/uspop10.tif` and `data/ba_inputs/demand15{e,w}_new.RDS` (all in the Zenodo archive), and the ERA5-Land NetCDFs in `data/era5land/` — the 36 native monthly files `era5land_t2m_YYYY_MM.nc` (10c), `coarsened_3x/` (10) and `coarsened_5x/` (10b). Paths are set in `00_setup.R` (see *Paths and environment variables* above).

**Building the ERA5-Land files** (`code/preprocessing/6_era5land_python/`):
1. **Python 3** with `cdsapi` and `xarray`; a Copernicus CDS account with the API key in `~/.cdsapirc`
2. `python3 download_era5land.py` downloads ERA5-Land hourly 2 m temperature for CONUS, 2016–2018, one NetCDF per month, into `data/era5land/` (or `CH3_ERA5LAND_DIR`)
3. `python3 coarsen_era5land.py 3` and `python3 coarsen_era5land.py 5` block-average to 0.3° and 0.5° (xarray block mean, not area-weighted) into `coarsened_3x/` and `coarsened_5x/`

**Run order:**
1. `10c_native_control.R` — processes native 0.1° through same terra pipeline (needs: ALL_DATA + native NetCDF files)
2. `10_coarsening_experiment.R` — 3x coarsening (needs: ALL_DATA + 3x coarsened NetCDF + native control from step 1)
3. `10b_coarsen_merra2_res.R` — 5x coarsening + combined table (needs: ALL_DATA + 5x coarsened + 3x results from step 2 + native control from step 1; generates `table_coarsening_summary.tex`)

### Perturbation analysis (script 11)

`11_perturbation_analysis.R` — Model-implied temperature sensitivity. Adds +1°C and +2°C to **grid-cell** temperatures (implemented as degree-hour thresholds of 17°C and 16°C on unperturbed cell temperatures, which is algebraically identical), recomputes CDH/HDH at every cell, population-weights to the BA level with the same cells and weights as the unperturbed baseline (rescaled to sum to one over the cells with data, as `01_load_data.R` does for the archived inputs, so that ΔCDH − ΔHDH = 1 at +1°C for every product), and predicts demand with each BA × product Weather Model fitted on the aligned 3-year sample. Each response is also split into the parts due to the CDH and HDH terms by perturbing one term at a time, with the small interaction split equally so that the parts add up to the response. Perturbation deltas (perturbed minus baseline, same grid) are applied to the aligned BA degree hours. Each BA's response is a ratio of mean exponentiated predictions over identical matched hours, so a constant retransformation (smearing) factor cancels from it. Regional totals add exponentiated predictions across BAs, so BA-specific factors would reweight them. `perturbation_smearing_check.csv` shows that weighting each BA by its model's Duan smearing factor, mean(exp(residual)), changes the totals by at most 0.0006 percentage points, and the summer totals reported in the paper by less than 0.0004. Seasons use the local `month` column of the aligned data; peak hours are the top 1% of observed demand per BA, held fixed across products.

**Required inputs** (beyond `ALL_DATA` from 01b):

| File | Contents / provenance |
|------|----------|
| `data/cells/merra2_temp_by_cell.RDS` | MERRA2 hourly 2 m temperature (°C) at the 2,779 population-weighted cells, 2016–2018; saved by the original MERRA2 preprocessing (`code/preprocessing/3_weather_to_ba/2_temp_pop_merra2.R`) |
| `data/cells/merra2_popweight.RDS` | MERRA2 cell → BA population weights on the same grid as the file above (ERCOT polygon ID 5723 is mapped to `sf_id` 1) |
| `data/cells/narr_temp_by_cell.RDS` | NARR 3-hourly 2 m temperature spline-interpolated to hourly (°C) at the 8,067 population-weighted cells, 2015–2018 (2016–2018 used); saved by the original NARR preprocessing (`code/preprocessing/3_weather_to_ba/2_temp_pop.R`) |
| `data/cells/narr_popweight.RDS` | NARR cell → BA population weights on the same grid as the file above |
| `data/era5land/era5land_t2m_YYYY_MM.nc` | 36 monthly ERA5-Land hourly 2 m temperature files (same files as script 10c) |
| `data/population/uspop10.tif` | NASA SEDAC 2010 population raster, aggregated ×32 and projected onto the monthly NetCDF template exactly as in 10c |
| `data/shapefiles/{east_15,west_15,ercot}.shp` | BA polygons used to build ERA5-Land weights on the NetCDF template |

The ERA5-Land population-weight file of the original preprocessing indexes the older daily-file raster layout and is **not** used: integer cell numbers only identify positions within the raster they were built on, so ERA5-Land weights are rebuilt on the monthly NetCDF template (`output/intermediate/popweight_era5land_nc_template.RDS`).

**Two stages.** Stage 1 (Parts A–C; 60–110 min in the clean-room tests, about 27–29 GB of RAM) turns cell-level temperatures into BA-level baseline and perturbed degree hours and saves them as an *intermediate* file, `output/intermediate/perturbation_ba_degree_hours.RDS` (with the rebuilt weights in `output/intermediate/popweight_era5land_nc_template.RDS`). These intermediates are inputs to the validation gate, not results. Stage 2 (Parts D–F; 3–15 min) runs the gate, fits the models, and writes the publication outputs; set `CH3_PERTURB_STAGE2_ONLY=1` to rerun stage 2 from the saved intermediate, which is re-validated against the aligned data every time.

**Validation gate** (`perturbation_validation.csv`, always written, also on failure): for every product × region, the unperturbed reconstruction must contain exactly the aligned BA IDs (31 BAs per product), cover every aligned BA-hour, and reproduce the aligned `cdh_18`/`hdh_18` with mean |error| ≤ 0.01 and max |error| ≤ 0.10 degree-hours. The script stops before writing any publication output if a gate fails. All nine product × region gates pass. With the weights of both sides rescaled to sum to one (since 2026-10-29), MERRA2 and NARR reproduce the aligned data to ~1e-13, and ERA5-Land to 0.00045 / 0.00066 / 0.00022 degree-hours mean (0.015 / 0.021 / 0.002 max) for East / West / ERCOT. Before the rescaling the ERA5-Land errors were 0.0013 / 0.0007 / 0.0002 mean (0.030 / 0.021 / 0.002 max); much of the earlier East error came from the slightly different water cells that the original and the NetCDF-template weights drop.

**Stale-output protection:** at start-up the script deletes the publication outputs of any previous run; stage 2 writes to `output/tables/perturbation_staging/` and promotes files to their final locations only after the gate has passed and every output exists. After a failed run `table_perturbation.tex` therefore does not exist and the paper's `\input` fails, so a stale perturbation table cannot be compiled into the PDF.

**Run order:** after 01 and 01b (it reads `ALL_DATA` and 01's `era5land_weight_mass.csv`); independent of 10–10c but shares their ERA5-Land inputs and weight construction.

**Outputs:** `perturbation_sensitivity.csv` (BA-level: % changes, baseline and perturbed summed predicted demand per window, fitted CDH/HDH coefficients, Duan smearing factor `smear`, mean summer ΔCDH and winter ΔHDH), `perturbation_smearing_check.csv` (regional totals with and without BA-specific smearing factors, by window and shift), `perturbation_summary.csv` (regional equal-BA means and regional totals, i.e. the change in summed predicted demand across the region's BAs within each window), `perturbation_paired.csv` (paired cross-product differences across BAs with descriptive standard errors, sd/√n, which do not reflect estimation uncertainty or dependence across BAs), `perturbation_stability.csv` (regional means from leave-one-year-out refits), `perturbation_decomposition.csv` (BA-level CDH/HDH decomposition per window and shift, with the fitted coefficients and the retained ERA5-Land weight masses of the archived inputs, `m_archived`, and of this script's reconstruction, `m_recon`), `perturbation_decomposition_summary.csv` (its equal-BA means and regional totals), `perturbation_validation.csv`, `table_perturbation.tex`, `table_perturbation_decomposition.tex` and `table_perturbation_stability.tex` (appendix), `fig_perturbation_sensitivity.pdf`.

## What Each Script Does

### 00_setup.R
- Loads all required R packages
- Sets every input path (the `data/` layout, with environment-variable overrides) and the output paths
- Defines model formulas (Baseline, Weather, Climate)
- Defines dataset metadata (resolution, source, etc.)
- Sets plotting theme and color scheme
- **Important**: every input path (`DATA_PATHS`, `SHAPE_FILES`, `POP_FILE`, `ERA5LAND_DIR`, `COARSEN3X_DIR`, `COARSEN5X_DIR`, `CELL_FILES`) is defined here; see *Paths and environment variables* above. Sourced automatically by every script; run on its own to check that the inputs are in place.

### 00b_ba_mapping.R (NEW -- BA identification)
- Maps sf_id (1-15) to constituent utility abbreviations and names for both interconnects
- Uses two-step lookup: aggregation polygon IDs → EIA crosswalk IDs → BA names
- Outputs: `output/ba_mapping.RDS`, `tables/ba_mapping.csv`, LaTeX tables (`table_ba_east.tex`, `table_ba_west.tex`)

### 01_load_data.R
- Loads all 9 demand-weather combined datasets:
  - East IC (15 BAs) x 3 datasets = 3 files
  - West IC (15 BAs) x 3 datasets = 3 files
  - ERCOT (1 BA) x 3 datasets = 3 files
- Rescales the ERA5-Land population weights to sum to one: the archived ERA5-Land series omit water cells without renormalizing, so they equal m × the population-weighted mean over cells with data; m (0.952–1, constant per BA) is recovered exactly from `cdh_18 - hdh_18 = temp - 18 m` and divided out of `temp`, `cdh_18`, `hdh_18`, `climH`, `climC` (NARR and MERRA2 have m = 1). Model fits are unchanged; temperature levels and coefficients become comparable across products. Writes `tables/era5land_weight_mass.csv`
- Validates column names, checks for missing values
- Prints summary statistics for temperature variables
- Saves consolidated `ALL_DATA` list to `output/all_data.RDS`

### 01b_align_samples.R (NEW -- methodology fix)
- **Key improvement**: The original compared datasets using slightly different sample sizes (NARR had 1-2 fewer obs per BA due to different NAs). This restricts each BA to the intersection of hours present in all 3 datasets, ensuring the baseline R² is exactly identical.
- Also loads the BA-specific optimal spline degrees of freedom from the published Roberts et al. (2022) paper (`splines_opt_e.RDS`, `splines_opt_w.RDS`)
- Outputs: `output/all_data_aligned.RDS`, `output/splines_optimal.RDS`

### 01c_temp_comparison.R (NEW -- temperature comparison)
- **Key improvement**: Direct comparison of temperature data across datasets before demand modeling results
- Per-BA summary statistics: mean, std, min, max temperature
- Pairwise correlations between datasets (East avg: ERA5-NARR 0.984, ERA5-MERRA2 0.993)
- Bias analysis: mean bias, MAE, RMSD between dataset pairs
- CDH/HDH correlation comparison
- Figures: temperature density plots, scatter plots, correlation heatmaps
- Outputs: `output/temp_comparison.RDS`, CSV tables, PDF figures

### 02_insample_r2.R (replication of original)
- Replicates the original Chapter 3 analysis: in-sample adjusted R² for all BAs
- Computes R² for three model specifications (Baseline, Weather, Climate) x 3 datasets
- Identifies which dataset "wins" for each BA
- Outputs: `output/insample_results.RDS`, CSV tables per region/model

### 02b_optimal_splines_comparison.R (NEW -- methodology fix)
- **Key improvement**: Chapter 3 used fixed df=5 for both hour and yhour splines, but the published paper used BA-specific optimal splines (hour_df=9-20, yhour_df=4-13). This script re-runs the comparison using the published optimal settings.
- Computes "marginal weather contribution" metric: % of unexplained variance (1 - baseline R²) closed by adding weather variables. This better communicates the magnitude of dataset differences.
- Compares whether the ERA5 > NARR > MERRA2 ranking holds under optimal splines
- Reports RMSE reduction from adding weather
- Outputs: `output/results_optimal_splines.RDS`, `tables/comparison_optimal_splines.csv`
- **Note**: Computationally intensive (1–2 hours) because optimal spline models have 800-1600 parameters each

### 03_cross_validation.R (NEW analysis)
- **Key improvement**: The original only did cross-validation for BA1. This extends to all 31 BAs.
- Leave-one-year-out CV (3 folds: 2016, 2017, 2018)
- Reports out-of-sample R² and RMSE for Weather and Climate models
- Compares in-sample vs out-of-sample results
- Outputs: `output/cv_results.RDS`, CSV tables

### 04_diebold_mariano.R (NEW analysis)
- **Key improvement**: Tests whether R² differences are statistically significant
- Implements the Diebold-Mariano (1995) test with Newey-West HAC standard errors
- Pairwise comparisons: ERA5 vs NARR, MERRA2 vs NARR, ERA5 vs MERRA2
- Reports significance levels for each BA
- Outputs: `output/dm_results.RDS`, `tables/dm_tests_all.csv`

### 04b_dm_bandwidth_sensitivity.R (NEW analysis)
- Tests DM results at HAC bandwidths of 29, 72, and 168 hours
- Saves BA-level test statistics and p-values for each bandwidth
- Outputs: `tables/dm_bandwidth_sensitivity.csv`, `tables/dm_bandwidth_sensitivity_detail.csv`

### 05_seasonal_analysis.R (NEW analysis)
- Decomposes held-out performance by season (Winter/Spring/Summer/Fall)
- Uses leave-one-year-out held-out predictions (not in-sample)
- Reports RMSE by season, region, and dataset
- Outputs: `output/seasonal_results.RDS`, CSV summary tables

### 06_summary_tables.R
- Generates LaTeX-formatted tables for direct inclusion in the paper:
  - Table 1: Dataset characteristics (resolution, source, coverage)
  - Table 2: In-sample R² for all BAs (East + West, Weather + Climate models)
  - Table 3: DM test summary (directional wins)
  - Table 4: Seasonal held-out RMSE comparison
- Outputs: `.tex` files in `output/tables/`

### 07_publication_figures.R
- Generates all publication-quality PDF figures:
  - Fig 1: Temperature distribution comparison across datasets
  - Fig 2: R² comparison bar charts (East IC)
  - Fig 3: R² comparison bar charts (West IC)
  - Fig 4: Climate model R² (East + West combined)
  - Fig 5: Seasonal performance heatmap
  - Fig 6: Spatial resolution vs R² relationship
  - Fig 7: DM test statistic visualization
- Outputs: PDF files in `output/figures/`

### 08_robustness.R (NEW analysis)
- Spline DF sensitivity: Tests df = {4,5,6,7,8} to show results are not driven by spline choice
- Peak vs off-peak hours: Compares RMSE during peak demand hours (11am-8pm) vs off-peak
- RMSE vs R² ranking consistency: Verifies that RMSE rankings match R² rankings
- Residual autocorrelation: Reports AR(1) correlation (relevant for DM test validity)
- Outputs: `output/robustness_results.RDS`, CSV tables

### functions.R
- `RMSE_R2_log_v1()`: Out-of-sample RMSE and R² for log-demand models
- `calc_insample_r2()`: In-sample R² for all BAs
- `cv_r2_one_ba()` / `cv_r2_all_bas()`: Cross-validation functions
- `dm_test()` / `dm_test_ba()`: Diebold-Mariano test implementation
- `get_season()` / `seasonal_r2()`: Seasonal decomposition helpers

## Data provenance

See `data/README.md` (file by file) and `code/preprocessing/README.md` (how each file was built). In brief: demand is the cleaned EIA-930 release v1.1 of Ruggles et al. (2020), summed over the constituent BAs of each consolidated region and converted to local time; weather is 2 m temperature from ERA5-Land (Copernicus CDS), NARR (NOAA PSL) and MERRA2 (NASA GES DISC), population-weighted with the NASA SEDAC 2010 U.S. Census Grid; BA polygons are HIFLD Control Areas consolidated by the overlap procedure of Roberts et al. (2022); the BA-specific optimal spline degrees of freedom are those of Roberts et al. (2022).

## Required R Packages

```r
install.packages(c(
  "tidyverse", "data.table", "lubridate",   # splines ships with base R
  "ggplot2", "gridExtra", "foreach", "doParallel",
  "xtable", "patchwork", "sf",
  "terra", "ncdf4"           # needed for the coarsening (10, 10b, 10c) and perturbation (11) scripts
))
```

## New Analyses Added (vs. Dissertation Chapter 3)

1. **Sample alignment** -- Restricts to identical observations across all 3 datasets (fixes subtle sample-size differences)
2. **Optimal spline comparison** -- Uses published BA-specific optimal splines instead of fixed df=5
3. **Marginal weather contribution metric** -- "% of unexplained variance closed" better communicates dataset differences
4. **Cross-validation for all BAs** -- Original only did CV for BA1
5. **Diebold-Mariano tests** -- Statistical significance of forecast differences
6. **Seasonal decomposition** -- Which season drives ERA5's advantage?
7. **Peak vs off-peak analysis** -- Does dataset choice matter more during peak demand?
8. **Spline sensitivity** -- Results robust to spline DF choice
9. **ERCOT unified analysis** -- All three datasets compared for ERCOT
10. **Proper summary tables** -- LaTeX-ready tables (original only had figures)
11. **CDH/HDH coefficient comparison** -- Do datasets imply different temperature sensitivity? (fitted coefficients per BA and product in `perturbation_sensitivity.csv`, script 11)
12. **Model-implied perturbation analysis** -- Uniform +1°C/+2°C perturbation of grid-cell temperatures (degree hours recomputed per cell, validated against the aligned BA data) through fitted demand models quantifies how dataset choice affects projected demand sensitivity to warming, with paired cross-product differences and leave-one-year-out stability checks
