# Chapter 3 Publication: How Reanalysis Temperature Choice Affects Hourly Electricity Demand Models

## Overview

This repository (<https://github.com/Sisihawaii/reanalysis-temperature-demand>) is the replication package for the journal-article version of Dissertation Chapter 3. `code/` holds the numbered analysis scripts that turn the BA-level inputs into every table, figure and number in the paper; `code/preprocessing/` archives the upstream scripts that built the 2016–2018 inputs from public sources, and `code/later_period/` holds the scripts that build the 2019–2020 inputs of the out-of-period validation; `data/` receives the inputs, which are not tracked by git (the BA-level files are archived on Zenodo under DOI [10.5281/zenodo.24982859](https://doi.org/10.5281/zenodo.24982859), the ERA5-Land files are re-downloadable, and the cell-level NARR/MERRA2 files used only by the perturbation analysis are available from the author). Tag `v1.0` is the release the paper describes (Appendix C), and its data are version 1.0 of the Zenodo record. See *Replication package* below.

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
│   ├── 05_seasonal_analysis.R <- Seasonal out-of-sample RMSE decomposition (new)
│   ├── 06_summary_tables.R    <- LaTeX-formatted tables for paper
│   ├── 07_publication_figures.R <- Publication-quality figures
│   ├── 07b_ba_map.R           <- Map of the consolidated BA regions, one panel per region
│   ├── 08_robustness.R        <- Robustness checks (new)
│   ├── 08b_extreme_temp.R     <- Extreme temperature analysis (new)
│   ├── 08c_common_mask.R      <- Products compared on the hours without imputed demand (new)
│   ├── 08d_terrain_regression.R <- Terrain, region size and the ERA5-Land lead by BA (new)
│   ├── 09_additional_figures.R <- Additional figures: RMSE by BA, heatmaps, warming responses by BA and on the map
│   ├── 10_coarsening_experiment.R <- Output-grid coarsening sensitivity (3x) (new)
│   ├── 10b_coarsen_merra2_res.R   <- 5x coarsening + combined results table (new)
│   ├── 10c_native_control.R       <- Native 0.1° ERA5-Land through same terra pipeline (new)
│   ├── 10d_era5_vs_era5land.R     <- ERA5 (0.25°) through the same pipeline, against ERA5-Land, NARR and MERRA2 (new)
│   ├── 10d_download_era5_0p25.py  <- Downloads the ERA5 monthly files for 10d (CDS account)
│   ├── 10e_coarsening_temp_diff.R <- How much block-averaging changes the BA-level temperature (Section 4.4 numbers)
│   ├── 11_perturbation_analysis.R <- Model-implied temperature sensitivity (new)
│   ├── 11b_perturbation_gw.R      <- Warming responses in gigawatts, non-coincident and coincident, with an illustrative capacity-payment equivalent (new)
│   ├── 11c_perturbation_bootstrap.R <- Block-bootstrap intervals for the warming responses and their cross-product differences (new)
│   ├── 11d_response_specification.R <- Temperature-response specification checks: lags, hinges, two knots (new)
│   ├── 12_later_period.R          <- Out-of-period validation on 2019–2020 (new)
│   ├── audit/narr_timing_rawcheck.R <- NARR time stamps vs. a raw NARR file (run by hand, not by run_all.sh)
│   ├── functions.R            <- Shared utility functions
│   ├── later_period/          <- Scripts that build the 2019–2020 inputs from public sources (run by hand)
│   └── preprocessing/         <- Upstream scripts that built the 2016–2018 inputs, archived as run (see its README)
├── data/                      <- Inputs; git-ignored except data/README.md, which documents the layout
│   ├── ba_inputs/             <- BA-level demand-weather files, demand, splines, crosswalk, IDs (Zenodo, 110 MB)
│   ├── shapefiles/            <- 15-BA polygons, lon/lat (Zenodo, 32 MB)
│   ├── population/            <- SEDAC 2010 population grid (Zenodo, 83 MB)
│   ├── later_period/          <- BA-level demand and weather for 2019–2020 (Zenodo, 39 MB)
│   ├── perturbation/          <- BA-level perturbation intermediate: baseline and perturbed degree hours (Zenodo, 88 MB)
│   ├── terrain/               <- ETOPO 2022 elevation, CONUS crop (Zenodo, 19 MB; script 08d)
│   ├── later_period_raw/      <- Raw downloads from which later_period/ is rebuilt (download scripts, 5 GB)
│   ├── era5land/              <- 36 monthly ERA5-Land NetCDFs + coarsened copies (download script, 5.6 GB)
│   ├── era5_0p25/             <- 36 monthly ERA5 NetCDFs at 0.25° (download script, 1.0 GB; optional for 10d)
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
| BA-level inputs for 2016–2018 (`data/ba_inputs/`, including the ERA5 series of script 10d) and 2019–2020 (`data/later_period/`), the BA-level perturbation intermediate (`data/perturbation/`), BA polygons (`data/shapefiles/`), population grid (`data/population/`), elevation crop (`data/terrain/`) | Zenodo archive, DOI [10.5281/zenodo.24982859](https://doi.org/10.5281/zenodo.24982859) — unzip into `data/` | 405 MB (309 MB zipped) |
| ERA5-Land monthly NetCDFs and their coarsened copies (`data/era5land/`) | re-download with `code/preprocessing/6_era5land_python/` (Copernicus CDS account) | 5.6 GB |
| Raw files behind `data/later_period/` (`data/later_period_raw/`) | needed to rebuild those inputs, and the cleaned demand release in `demand/v1.2/` also by script 08c; `code/later_period/` downloads them (NOAA PSL and Zenodo without an account, Copernicus CDS and NASA Earthdata with one) | 5 GB |
| NARR and MERRA2 cell-level temperatures (`data/cells/`) | script 11 only; not publicly archived, available from the author on request (checksums and the original NASA request in `data/README.md`). `code/preprocessing/3_weather_to_ba/` documents how they were built from the NOAA and NASA files, but needs adapting to rerun | 5.1 GB |

With the repository and the Zenodo archive alone, scripts 00b–09 and 12 reproduce every table and figure except those of the coarsening experiment and the perturbation analysis, and the perturbation results (11, 11b, 11c, 11d) can be regenerated from the archived BA-level intermediate with `CH3_PERTURB_STAGE2_ONLY=1` (see *Perturbation analysis*). One script in that range, 08c (imputed demand hours), also needs the cleaned demand release in `data/later_period_raw/demand/v1.2/`, which `code/later_period/1_download_public.sh` downloads without an account; without it, 08c writes a note and exits. The coarsening scripts (10, 10b, 10c) additionally need `data/era5land/`; stage 1 of the perturbation script (11), which builds the intermediate from the cell-level files, needs `data/era5land/` and `data/cells/`. `data/README.md` documents the layout and provenance of each input file; `code/preprocessing/README.md` documents how the inputs were built.

### Paths and environment variables

All input paths are defined once in `code/00_setup.R` and default to the `data/` layout. Scripts can be run with `Rscript code/<script>.R` from any working directory, or `source()`d from R; outputs are written to `output/` next to `code/`.

| Variable | Default | Used by |
|----------|---------|---------|
| `CH3_ROOT` | directory containing `code/` (auto-detected) | all scripts |
| `CH3_DATA_DIR` | `<root>/data` | all scripts |
| `CH3_ERA5LAND_DIR` | `<data>/era5land` | 10c, 11 |
| `CH3_COARSEN3X_DIR`, `CH3_COARSEN5X_DIR` | `<era5land>/coarsened_3x`, `<era5land>/coarsened_5x` | 10, 10b |
| `CH3_CELL_DIR` | `<data>/cells` | 11, `code/later_period/3_build_weather.R` |
| `CH3_LATER_RAW_DIR` | `<data>/later_period_raw` | `code/later_period/` |
| `CH3_PERTURB_STAGE2_ONLY` | `0` | 11 (`1` reruns stage 2 from the saved intermediate, in `output/intermediate/` or `data/perturbation/`) |
| `CH3_BOOT_DRAWS` | `300` | 11c (number of weekly-block draws; the longer block lengths get half as many) |
| `CH3_BOOT_SUMMARY_ONLY` | `0` | 11c (`1` skips the refits and rebuilds the summaries and the table from the saved draws in `output/intermediate/`) |

### Input file format

Each `DW*.RDS` file in `data/ba_inputs/` is a `data.table` with one row per BA-hour and columns: `sf_id` (BA identifier, 1–15), `demand` (hourly demand, MW), `hour`, `yhour` (hour of year), `year`, `month`, `weekdaynum`, `trend1` (linear trend), `cdh_18`, `hdh_18` (cooling/heating degree-hours at 18°C threshold), `climH`, `climC` (population-weighted interactions of each grid cell's 3-year average CDH/HDH with the current-hour degree hours), plus `temp` and UTC / local timestamps.

**Temperature-to-CDH/HDH pipeline** (`code/preprocessing/3_weather_to_ba/`):
1. Hourly grid-cell temperatures from each reanalysis product (NARR's 3-hourly values are spline-interpolated to hourly per cell)
2. CDH = max(T − 18, 0) and HDH = max(18 − T, 0) computed per grid cell per hour
3. Population weights from NASA SEDAC U.S. Census Grids (Summary File 1), 2010, at ~1 km resolution (DOI: 10.7927/H40Z716C), aggregated to match each product's grid
4. Population-weighted average CDH/HDH computed per BA per hour. ERA5-Land has no values over water; the archived ERA5-Land series drop those cells without rescaling the weights, which `01_load_data.R` corrects (see `data/README.md`)
5. Climatological norms (`climH`, `climC`) are population-weighted interactions of each grid cell's 3-year average (2016–2018) CDH/HDH with the current-hour degree hours, aggregated per BA

**Electricity demand:** EIA Form 930 hourly demand as screened and imputed in the *EIA_Cleaned_Hourly_Electricity_Demand_Data* release v1.1 (Ruggles et al. 2020, *Scientific Data*, DOI 10.1038/s41597-020-0483-x; data DOI 10.5281/zenodo.3690240), summed into 15 consolidated BAs per interconnect following the methodology in Roberts et al. (2022, *iScience*) (`code/preprocessing/2_demand/`).

**2019–2020 inputs:** the four files in `data/later_period/` hold hourly demand and each product's population-weighted temperature and degree hours for the same 31 regions, keyed by `region`, `sf_id` and UTC hour. They come from later releases of the same demand data set (v1.2 and v1.4) and from the raw reanalysis files; see *Out-of-period validation* below and `data/README.md`.

### Package versions

The reported results were produced with R 4.5.2 and: `tidyverse` 2.0.0, `data.table` 1.17.8, `splines` (base), `lubridate` 1.9.4, `ggplot2` 4.0.0, `xtable` 1.8-4, `patchwork` 1.3.2, `sf` 1.0-21, `foreach` 1.5.2, `doParallel` 1.0.17, `gridExtra` 2.3; for scripts 10–11 also `terra` 1.8-60 and `ncdf4` 1.24.

### Verification

**Current outputs.** The outputs in this repository come from a full run of the pipeline, `bash run_all.sh all`, on 2026-11-02 (147 minutes, every script without errors). That run followed a code review which made these changes:
- moved the archived NARR series one hour earlier;
- put West BA 1 on Mountain time;
- based the Diebold-Mariano tests on weekly means;
- extended the robustness checks;
- embedded the figure fonts.

See `CHANGELOG.md`. In that run all nine reconstruction gates of script 11 passed, and the timing check in `01_load_data.R` found every product aligned with ERA5-Land at lag 0. The from-scratch test below reproduced these outputs exactly.

On 2026-11-04, after a further review, two parts were rerun. `01_load_data.R` was rerun to write the NARR timing audit below; `output/all_data.RDS` is unchanged byte for byte. Stage 2 of script 11 was rerun with a stricter validation gate. All nine gates passed, and every output is unchanged except `perturbation_validation.csv`, which gained the `keys_unique` column.

On 2026-11-06, scripts 12 (out-of-period validation) and 11b (gigawatt illustration) were added, with the 2019–2020 inputs built by `code/later_period/` (see *Out-of-period validation* below). Their outputs come from runs in the project on that day; no other output changed. The from-scratch test of 2026-11-06 below covers the whole pipeline with them.

On 2026-11-18, after the tenth review, scripts 11c (bootstrap intervals) and 11d (response specification) were added; 11b gained the coincident calculation, 12 the 2019-only and demand-footprint rows, 01c the residualized correlations, and 08b and 09 changed labels and colours. Their outputs come from runs in the project on that day (the bootstrap on 8 cores, 111 minutes); no other output changed. The from-scratch test of 2026-11-18 below reproduced every output, on both routes.

On 2026-11-20 and 2026-11-21, `07b_ba_map.R` was rerun after the region numbers were moved to the visual centre of each region (then, for the three Florida regions, off the peninsula with leader lines) and the best-dataset map was dropped; `fig_ba_map_best_dataset.pdf` no longer exists. On 2026-11-23 and 2026-11-24, figure scripts were rerun for presentation changes only. `09_additional_figures.R`: the RMSE-by-BA figure (Figure 2; RMSE levels and ERA5-Land's percentage difference with Diebold-Mariano significance, all 31 BAs) redesigned and its two x-axes aligned; the Taylor diagram dropped (`fig_taylor_diagram.pdf` deleted); and the BA-level warming-response figure moved to this script from script 11 and redesigned as two appendix figures, `fig_perturbation_ba.pdf` (the three products' summer responses, and ERA5-Land's differences for summer and peak hours with BA-level 95% intervals from the bootstrap draws of 11c) and `fig_perturbation_map.pdf` (the summer differences on the map), in place of `fig_perturbation_sensitivity.pdf` (deleted). `07b_ba_map.R`: polygons simplified for display (the numbered overview `fig_ba_map_ids.pdf`, 4.6 MB, replaced by `fig_ba_regions_each.pdf`, one panel per region, 0.4 MB), with the map helpers moved to `functions.R`. `01c_temp_comparison.R`: the correlation heatmap replaced by a dot plot of the raw and residualized correlations. After its figure block was removed, stage 2 of `11_perturbation_analysis.R` was rerun from the saved intermediate. Every other output of these scripts was checked against its previous version: the CSV tables and the perturbation tables are byte-identical (`perturbation_validation.csv` differs only in its run timestamp) and the other figures pixel-identical at 150 dpi, and those figures were kept at their previous bytes. Later on 2026-11-24, after a consistency review of methods, code and text (CHANGELOG), `06_summary_tables.R` and `00b_ba_mapping.R` were rerun for caption changes only (the "Better" criterion of Table 4; the Region column of Tables 11–12) and `11d_response_specification.R` for one new output, `response_specification_fit_vs_contrast.csv`; every other output of the three scripts is byte-identical, and seven unchanged tables that differed only in their xtable date comment were kept at their previous bytes. On 2026-12-01, `11d_response_specification.R` was rerun (4.4 minutes on 4 cores) after it gained the gigawatt comparison of the baseline and lag specifications: one new output, `response_specification_gw.csv`, a new last column in `table_response_specification.tex`, and its three other CSVs byte-identical; and again the same day for a table change only (second panel restricted to the baseline and lag specifications), with all four CSVs byte-identical. Later on 2026-12-01, after a publication-readiness review of the text (CHANGELOG), `01c_temp_comparison.R` and `06_summary_tables.R` were rerun for a formatting change only (Tables 2 and 17 now use booktabs rules with the caption above, like the other tables) and stage 2 of `11_perturbation_analysis.R` from the saved intermediate for a caption change in `table_perturbation.tex` ("responses" in place of "sensitivity"); every other output of the three scripts is byte-identical, six tables that differed only in their xtable date comment and three figures that are pixel-identical at 150 dpi were kept at their previous bytes, and `perturbation_validation.csv` differs only in its run timestamp.

**NARR timing audit.** `01_load_data.R` writes the evidence for the one-hour NARR correction to `tables/narr_timing_audit.csv`:
- Each BA's archived hourly series was re-interpolated with a cubic spline from the hours of one UTC phase at a time. Only the 01, 04, …, 22 UTC hours reproduce it, to within 1.3e-9 °C. From the other two phases, the largest error is 0.7–1.0 °C.
- The archived series ends at 22:00 UTC on 2018-12-31, one hour after NARR's last analysis (ERA5-Land ends at 23:00).
- Before the shift, NARR's hour-to-hour temperature changes correlate best with ERA5-Land's at +1 h in all 31 BAs; after it, at lag 0 in all 31.
- MERRA2, which is not shifted, peaks at lag 0 in 30 of 31 BAs. In West BA 4 the correlations at −1 h and 0 are 0.874 and 0.869, a difference too small to indicate an offset.
- West BA 1's UTC offset was −6/−5 h (standard/daylight time) before the El Paso correction and is −7/−6 h after it.

`code/audit/narr_timing_rawcheck.R` checks the correction against a raw NARR file. It is not part of `run_all.sh`, because it needs NOAA PSL's `air.2m.2016.nc` and the request-only `cells/narr_temp_by_cell.RDS`. On 2026-11-04 it sampled 25 cells at random. For every one, the archived values stamped 01, 04, 07 and 10 UTC on 2016-01-01 equal a raw grid cell's analyses at 00, 03, 06 and 09 UTC exactly. None of the 25 matches any raw grid cell at the analysis times themselves. The results are in `tables/narr_timing_rawcheck.csv`.

**From-scratch test of 2026-12-14.** Before the release, the package was tested on the public route, on commit `5daf237` (then the head of `main` on GitHub; the commits after it, up to `v1.0`, add `CITATION.cff` and change only text, not the code or any output):
- The commit was exported with `git archive` into an empty folder, without its outputs and `paper.pdf`. The Zenodo archive (39 files) was unzipped into `data/`, where all SHA-256 checksums matched.
- Of the inputs outside the archive, only public ones were linked in, from the author's copies: `data/era5land/` (with its coarsened copies) and `data/later_period_raw/` (for the demand release read by 08c). Without `data/cells/` and `data/era5_0p25/`, script 11 ran stage 2 from `data/perturbation/` (`CH3_PERTURB_STAGE2_ONLY=1`), where all nine validation gates passed, and 10d read the archived ERA5 series.
- All 29 scripts (00_setup and 00b–12, now including 08c, 08d, 10d and 10e) ran without errors in the order of `run_all.sh all`, in 279 minutes.
- The paper compiled from the regenerated outputs without errors or undefined references (63 pages). Its text is identical to that of `paper.pdf` at that commit, and every page is pixel-identical at 100 dpi.
- The laptop slept with its lid closed for about 25 minutes while 02b ran, so the times of 02b and of the whole run are not comparable with the earlier tests and are not used in the table below; the other scripts' times are close to the table's.

Compared with the outputs in this repository (125 regenerated; the four tables written by the hand-run scripts, `narr_timing_rawcheck.csv`, `later_demand_release_checks.csv`, `later_weather_rebuild_validation.csv` and `later_demand_constituents.csv`, are not regenerated by `run_all.sh`):

| Result | Files |
|--------|------:|
| Byte-identical, including every CSV and RDS output except the one below | 97 |
| Identical except the run timestamp (`perturbation_validation.csv`) | 1 |
| Identical except the xtable date comment | 10 |
| Identical text and rendering (pixel-identical at 150 dpi), differing only in the embedded creation date (PDF figures) | 17 |

**From-scratch test of 2026-11-18.** After the tenth review, the package was tested on two routes in one clean copy:
- The repository files (the tracked files and the not yet committed ones) were copied into an empty folder, and every output, including `paper.pdf`, was deleted. The Zenodo archive (37 files) was unzipped into `data/`, where all SHA-256 checksums matched.
- Route 1, the full pipeline: with `data/era5land/` and `data/cells/` linked in and no `CH3_*` environment variable set, all 25 scripts (00_setup and 00b–12, now including 11c and 11d) ran without errors in the order of `run_all.sh all`, in 268 minutes. The BA-level intermediate that stage 1 of script 11 built from the cell-level files has the archive's checksum (`351cb353…`).
- Route 2, the public route: the cell-level link and the stage-1 intermediate were removed, and stage 2 of script 11 and scripts 11b, 11c and 11d were run again with `CH3_PERTURB_STAGE2_ONLY=1` from `data/perturbation/`, in 120 minutes. Every output of the four scripts is byte-identical to route 1's (21 files, including the bootstrap draws; `perturbation_validation.csv` differs only in its run timestamp, and the figure is pixel-identical).
- The paper compiled from the regenerated outputs without errors or warnings (52 pages). Its text is identical to that of `paper.pdf` in this repository.
- The wall times are in line with the earlier idle-machine runs and are used in the table below.

Compared with the outputs in this repository (128 regenerated; the four tables written by the hand-run scripts, `narr_timing_rawcheck.csv`, `later_demand_release_checks.csv`, `later_weather_rebuild_validation.csv` and `later_demand_constituents.csv`, are not regenerated by `run_all.sh`):

| Result | Files |
|--------|------:|
| Byte-identical, including every CSV and RDS output except the one below | 99 |
| Identical except the run timestamp (`perturbation_validation.csv`) | 1 |
| Identical except the xtable date comment | 10 |
| Identical text and rendering (pixel-identical at 150 dpi), differing only in the embedded creation date (PDF figures) | 18 |

**From-scratch test of 2026-11-06.** The package was tested again after scripts 11b and 12 were added:
- The repository files (the tracked files and the new, not yet committed ones) were copied into an empty folder, and every output, including `paper.pdf`, was deleted.
- The Zenodo archive was unzipped into `data/`, where all SHA-256 checksums matched, and the ERA5-Land and cell-level files were linked in.
- With no `CH3_*` environment variable set, all 23 scripts (00_setup and 00b–12) ran without errors in the order of `run_all.sh all`. The test began with the archive of 35 files, before the MERRA2 series of 2019–2020 existed; when that series was built, the archive grew to 36 files, and `00_setup.R`, `12_later_period.R` and the new file were copied into the test folder, where 00_setup (no missing input), 12 and 11b were run again.
- The paper compiled from the regenerated outputs without errors or warnings (46 pages). Its text is identical to that of `paper.pdf` in this repository.
- The laptop ran on battery and slept repeatedly with its lid closed between about 12:30 and 13:45 during the run, so the wall times of this test are not comparable with the earlier ones; they are not used in the table below, except for 11b and 12.

Compared with the outputs in this repository (103 regenerated; the three tables written by the hand-run scripts, `narr_timing_rawcheck.csv`, `later_demand_release_checks.csv` and `later_weather_rebuild_validation.csv`, are not regenerated by `run_all.sh`):

| Result | Files |
|--------|------:|
| Byte-identical, including every CSV and RDS output except the one below | 74 |
| Identical except the run timestamp (`perturbation_validation.csv`) | 1 |
| Identical except the xtable date comment | 10 |
| Identical text and rendering (pixel-identical at 150 dpi), differing only in the embedded creation date (PDF figures) | 18 |

**From-scratch test of 2026-11-03.** The package was tested from scratch on 2026-11-03, after the code review, on commit `8d27633` (the head of `main` on GitHub):
- The repository was cloned into an empty folder, and every output, including `paper.pdf`, was deleted.
- The Zenodo archive was unzipped into `data/`, where all 32 SHA-256 checksums matched, and the ERA5-Land and cell-level files were linked in.
- With no `CH3_*` environment variable set, all 21 scripts (00_setup and 00b–11) ran without errors, in 147 minutes.
- The paper compiled from the regenerated outputs without errors or warnings. Its text is identical to that of `paper.pdf` in this repository except the date on the title page.

Compared with the outputs in this repository:

| Result | Files |
|--------|------:|
| Byte-identical, including every CSV and RDS output except the one below | 61 |
| Identical except the run timestamp (`perturbation_validation.csv`) | 1 |
| Identical except the xtable date comment | 10 |
| Identical text and rendering (pixel-identical at 150 dpi), differing only in the embedded creation date (PDF figures) | 18 |

**Earlier tests.** From-scratch tests on 2026-10-28 and 2026-10-29 reproduced the outputs of the versions current then. A second copy with only the Zenodo archive in `data/` ran `bash run_all.sh` from another working directory (2026-10-28).

## Running Order

`bash run_all.sh` runs the core analysis (scripts 00b–09 and 12) in the order below; `bash run_all.sh all` adds the coarsening and perturbation scripts. Each script's console output goes to `logs/`, and the run stops at the first failure. `Rscript code/00_setup.R` on its own checks that the BA-level inputs are in place; every script sources it.

To run scripts one at a time, keep this order. Each script reads only outputs of scripts above it (`ALL_DATA` is `output/all_data_aligned.RDS` from 01b), with one exception: the two warming-response figures of `09_additional_figures.R` need the outputs of 11 and the bootstrap draws of 11c (with them, 09 also writes `perturbation_ba_intervals.csv`, the BA-level ERA5-Land-minus-other differences with their 95% percentile intervals, the source of the figure's filled symbols and of the "28 of 31" and "31 of 31" counts in Section 4.3). Without them the script skips those figures, and `run_all.sh all` runs it again after 11d.

| Script | Reads outputs of | Time (min) | Peak RAM (GB) |
|--------|------------------|-----------:|--------------:|
| `00b_ba_mapping.R` | — | <1 | 0.2 |
| `01_load_data.R` | — | <1 | 1.4 |
| `01b_align_samples.R` | 01 | <1 | 1.9 |
| `01c_temp_comparison.R` | 01b | <1 | 2.2 |
| `02_insample_r2.R` | 01b | 2–3 | 2.3 |
| `02b_optimal_splines_comparison.R` | 01b, 02 | 56–120 | 11.8 |
| `03_cross_validation.R` | 01b, 02 | 4–6 | 1.8 |
| `04_diebold_mariano.R` | 01b | 7–11 | 2.4 |
| `04b_dm_bandwidth_sensitivity.R` | 01b | 2 | 2.2 |
| `05_seasonal_analysis.R` | 01b | 2–3 | 1.7 |
| `08_robustness.R` | 01b, 02 | 4 | 4.3 |
| `08b_extreme_temp.R` | 01b | 5 | 1.9 |
| `08c_common_mask.R` | 01b, 03; the cleaned demand release under `data/later_period_raw/` | 5 | ≈2 |
| `06_summary_tables.R` | 02, 03, 04, 05 | <1 | 0.2 |
| `07_publication_figures.R` | 01, 02, 04, 05 | <1 | 1.0 |
| `07b_ba_map.R` | — | <1 | 0.9 |
| `09_additional_figures.R` | 03, 04, 05, 08; 11 and 11c for the warming-response figures | <1 | 0.7 |
| `12_later_period.R` | 01b, 03, 04 | 3–4 | 5.7 |
| `10c_native_control.R` | 01b | 28–83 | 16.2 |
| `10_coarsening_experiment.R` | 01b, 10c | 5 | 32.7 |
| `10b_coarsen_merra2_res.R` | 01b, 10, 10c | 4 | 14.4 |
| `10e_coarsening_temp_diff.R` | 01b, 10, 10b, 10c | <1 | ≈2 |
| `10d_era5_vs_era5land.R` | 01b, 03, 10b; `data/era5_0p25/` or the archived BA series | 5 | ≈3 |
| `08d_terrain_regression.R` | 01b, 03, 04, 10b; `data/terrain/` | 1 | ≈5 |
| `11_perturbation_analysis.R` | 01, 01b | 27–113 | 29.1 |
| `11b_perturbation_gw.R` | 01b, 11 | <1 | 2.3 |
| `11c_perturbation_bootstrap.R` | 01b, 11, 11b | 111–112 | 3.0 |
| `11d_response_specification.R` | 01b, 03, 11 | 4–8 | 2.9 |

Times and peak RAM span the from-scratch tests of 2026-10-28, 2026-10-29, 2026-11-03 and 2026-11-18 and the full run of 2026-11-02 described under *Verification*; those of 11b and 12 also cover the runs of 2026-11-06, and those of 08c, 08d and 10d come from their first runs on 2026-12-07 (RAM from the process size observed during the run, so approximate). All were on an Apple M1 Max with 10 cores, 64 GB RAM and R 4.5.2, so they are indicative:
- On an otherwise idle machine (2026-11-02 and 2026-11-03), the pipeline of 21 scripts took 147 minutes, including 84 minutes for the core analysis.
- In the 2026-10-29 test, a background system process used more than one core, which roughly doubled the time of the parallelized scripts (02b, 10c, 11).
- In the 2026-11-18 test, the full pipeline of 25 scripts took 268 minutes: 88 for the core analysis (00b–09 and 12), 68 for the coarsening and perturbation scripts 10c–11b and 11d, and 112 for the bootstrap (11c). The archive route (stage 2 of script 11 from `data/perturbation/`, then 11b–11d) took 120 minutes, of which 3.4 for stage 2 of script 11 (3.2 GB).

Peak RAM is the largest measured value. For 08, which fits its 375-model spline grid in parallel on (cores − 2) forked workers, and for 11c, 11d and 12, which fork workers in the same way, it is that of the largest single process. The core analysis takes 1.5–2.5 hours and needs about 12 GB of RAM; the coarsening and perturbation scripts need up to about 33 GB, and the bootstrap about two hours on 8 cores.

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
4. `10e_coarsening_temp_diff.R` — the mean absolute hourly difference between each arm's BA-level temperature (0.3°, 0.5°, native control) and the ERA5-Land series of the aligned sample, by BA and by interconnect (needs: ALL_DATA and the `DW*_era5_{coarse,coarse5x,native_control}.RDS` files of steps 1–3; writes `coarsening_temp_diff.csv` and `coarsening_temp_diff_by_ba.csv`, the source of the "0.03 to 0.37 °C" sentence of Section 4.4; under a minute)
5. `10d_era5_vs_era5land.R` — ERA5, the 31 km atmospheric reanalysis from which ERA5-Land is derived (a diagnostic in Section 4.4, not a fourth candidate product), on its 0.25° delivery grid (needs: ALL_DATA, `cv_results_all.csv` from 03, `coarsening_experiment_full.csv` from 10b, and either the 36 monthly files in `data/era5_0p25/` from `10d_download_era5_0p25.py` or the archived BA series `data/ba_inputs/weather_era5_0p25.RDS`)

**ERA5 against ERA5-Land (`10d_era5_vs_era5land.R`).** ERA5 enters the paper only as a parent-product benchmark (Section 4.4), not as a fourth candidate product: the main comparison is designed as a contrast of three independent reanalysis systems, and ERA5 belongs to the same system as ERA5-Land. ERA5-Land is ECMWF's land-surface model rerun offline at 9 km, forced by ERA5 (31 km) with an elevation correction, without data assimilation of its own; ERA5 and ERA5-Land therefore share the atmosphere, the observations and the assimilation and differ only in the land rerun. The script builds population weights on the 0.25° grid exactly as `code/later_period/3_build_weather.R` does for ERA5-Land (SEDAC counts summed over 32 × 32 blocks, interpolated bilinearly, times each cell's share inside the region), computes the BA series (815,424 BA-hours; saved to `data/ba_inputs/weather_era5_0p25.RDS` when absent, otherwise the rebuild must equal the archived file), replaces the ERA5-Land weather columns of the aligned sample by ERA5's on the same hours, and runs the Weather Model's leave-one-year-out cross-validation and the Diebold-Mariano tests with weekly blocks against ERA5-Land, NARR and MERRA2. Outputs: `era5_0p25_by_ba.csv` (RMSE, R², DM statistics and p-values, the main products' RMSE, the coarsened arms, and the BA-level temperature agreement with ERA5-Land), `era5_0p25_summary.csv` (regional means and counts) and `table_era5_vs_era5land.tex` (Section 4.4). Result: ERA5 keeps most of ERA5-Land's advantage (RMSE vs NARR −8.1/−3.4/−11.9% East/West/ERCOT against ERA5-Land's −9.8/−3.4/−17.7%); in descriptive terms, the increment associated with the ERA5-Land product is about a sixth of the gap in the East, a third in ERCOT and none in the West; the comparison does not separate resolution, elevation adjustment, land masking and the offline land model within that increment. Runs in about 5 minutes from the monthly files (the BA series takes under a minute).

### Imputed-hours and terrain checks (scripts 08c, 08d)

**Imputed demand hours (`08c_common_mask.R`).** The cleaned EIA-930 demand of Ruggles et al. (2020) replaces hours flagged as missing or anomalous (`category` ≠ `OKAY`) by imputed values. The script reads the `category` field of every constituent balancing authority of the 31 regions from `release_2019_Oct` under `data/later_period_raw/demand/v1.2/` (downloaded by `code/later_period/1_download_public.sh`; twelve generation-only constituents have no demand file and contribute no demand), marks for every region-hour whether any constituent is imputed (strict mask) and whether imputed constituents carry more than 1% of the region's demand (loose mask), and compares the products on the remaining hours in two ways: with the held-out residuals of the main analysis (Weather Model, leave-one-year-out) evaluated on the masked hours, and with the models re-estimated on the strict-mask hours. RMSE is fold-averaged as in script 03, and the all-hours rows must reproduce `cv_results_all.csv` (checked to 1e-10); Diebold-Mariano tests use weekly blocks as in script 04. Without the demand release the script writes a note and exits, so that `run_all.sh` can run from the Zenodo archive alone. Outputs: `common_mask_hours.csv` (share of masked hours and of imputed demand by BA), `common_mask_by_ba.csv`, `common_mask_summary.csv` (Section 4.5). Result: 3.0/4.4/0.9% of hours are masked in East/West/ERCOT; the regional mean ERA5-Land–NARR differences move from −9.8/−3.4/−17.7% to −10.5/−3.5/−18.0%, no count of BAs with lower RMSE changes, and the counts of significant tests change by at most one. About 5 minutes.

**Terrain regression (`08d_terrain_regression.R`).** Tests the Discussion's terrain explanation of the Western exceptions. From `data/terrain/etopo2022_60s_conus.tif` (ETOPO 2022 one-arc-minute elevation, NOAA NCEI; see `data/README.md` for how the crop was saved) and `data/population/uspop10.tif` resampled to its cells, the script computes for each region the population-weighted mean and SD of elevation over land cells, the population-weighted mean of the SD of elevation within 0.1°, 0.3° and 0.5° blocks (the sub-grid relief a product on the ERA5-Land, NARR or MERRA2 grid cannot resolve), the area in NAD83 Conus Albers (EPSG:5070) and the mean demand, and relates them to the ERA5-Land–NARR RMSE difference, the Diebold-Mariano statistic (03, 04) and the 0.3° coarsening loss (10b) by Spearman correlations and regressions with HC3 standard errors, within the West, within the East, and pooled with a region effect (ERCOT, one observation, is left out of the pooled regressions). Cells are assigned by their centres; exact coverage fractions of the detailed polygons take over half an hour at this resolution and change nothing. Outputs: `terrain_by_ba.csv`, `terrain_correlations.csv`, `terrain_regressions.csv` (Discussion). Result: within the West the ERA5-Land lead is unrelated to relief (Spearman −0.05) and related to region area (0.63, p = 0.01; 4.0 percentage points per log unit of area); the East shows neither relation. About 1 minute.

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

**Two stages.** Stage 1 (Parts A–C; 25–110 min in the runs so far, about 27–29 GB of RAM) turns cell-level temperatures into BA-level baseline and perturbed degree hours and saves them as an *intermediate* file, `output/intermediate/perturbation_ba_degree_hours.RDS` (with the rebuilt weights in `output/intermediate/popweight_era5land_nc_template.RDS`). These intermediates are inputs to the validation gate, not results. Stage 2 (Parts D–F; 3–15 min) runs the gate, fits the models, and writes the publication outputs; set `CH3_PERTURB_STAGE2_ONLY=1` to rerun stage 2 from the saved intermediate, which is re-validated against the aligned data every time.

**Validation gate** (`perturbation_validation.csv`, always written, also on failure): for every product × region, the unperturbed reconstruction must contain exactly the aligned BA IDs (31 BAs per product), have no duplicate (BA, hour) keys on either side, match every aligned BA-hour exactly once, and reproduce the aligned `cdh_18`/`hdh_18` in every BA. The reconstruction covers every hour of 2016–2018, so it also has 715 BA-hours outside the aligned sample; these are not used. For ERA5-Land, whose weights are rebuilt on another grid, each BA's mean |error| must be ≤ 0.01 and its max |error| ≤ 0.10 degree-hours. NARR and MERRA2 are rebuilt from the original cells and weights, so they must match to 1e-9. The script stops before writing any publication output if a gate fails; `perturbation_validation.csv` from a previous run is deleted at start-up. All nine product × region gates pass. With the weights of both sides rescaled to sum to one (since 2026-10-29), MERRA2 and NARR reproduce the aligned data to ~1e-13, and ERA5-Land to 0.00045 / 0.00066 / 0.00022 degree-hours mean (0.015 / 0.021 / 0.002 max) for East / West / ERCOT. Before the rescaling the ERA5-Land errors were 0.0013 / 0.0007 / 0.0002 mean (0.030 / 0.021 / 0.002 max); much of the earlier East error came from the slightly different water cells that the original and the NetCDF-template weights drop.

**Stale-output protection:** at start-up the script deletes the publication outputs of any previous run; stage 2 writes to `output/tables/perturbation_staging/` and promotes files to their final locations only after the gate has passed and every output exists. After a failed run `table_perturbation.tex` therefore does not exist and the paper's `\input` fails, so a stale perturbation table cannot be compiled into the PDF.

**Run order:** after 01 and 01b (it reads `ALL_DATA` and 01's `era5land_weight_mass.csv`); independent of 10–10c but shares their ERA5-Land inputs and weight construction.

**Outputs:** `perturbation_sensitivity.csv` (BA-level: % changes, baseline and perturbed summed predicted demand per window, fitted CDH/HDH coefficients, Duan smearing factor `smear`, mean summer ΔCDH and winter ΔHDH), `perturbation_smearing_check.csv` (regional totals with and without BA-specific smearing factors, by window and shift), `perturbation_summary.csv` (regional equal-BA means and regional totals, i.e. the change in summed predicted demand across the region's BAs within each window), `perturbation_paired.csv` (paired cross-product differences across BAs with descriptive standard errors, sd/√n, which do not reflect estimation uncertainty or dependence across BAs), `perturbation_stability.csv` (regional means from leave-one-year-out refits), `perturbation_decomposition.csv` (BA-level CDH/HDH decomposition per window and shift, with the fitted coefficients and the retained ERA5-Land weight masses of the archived inputs, `m_archived`, and of this script's reconstruction, `m_recon`), `perturbation_decomposition_summary.csv` (its equal-BA means and regional totals), `perturbation_validation.csv`, `table_perturbation.tex`, `table_perturbation_decomposition.tex` and `table_perturbation_stability.tex` (appendix). The appendix figures of the BA-level responses (`fig_perturbation_ba.pdf`, `fig_perturbation_map.pdf`) are drawn from these outputs and the bootstrap draws of 11c by `09_additional_figures.R`.

**Running from the archived intermediate.** `data/perturbation/perturbation_ba_degree_hours.RDS` in the Zenodo archive is the stage-1 intermediate of 2026-11-02 (checksum in the manifest and in `data/README.md`). With `CH3_PERTURB_STAGE2_ONLY=1`, script 11 reads it from `output/intermediate/` if stage 1 has run locally and otherwise from `data/perturbation/` (`perturbation_intermediate()` in `00_setup.R`, which stops with a message if neither exists), re-validates it against the aligned data and regenerates every perturbation output; scripts 11b–11d read it the same way. This route reproduces the model results without the cell-level files; it does not reproduce the construction of the intermediate.

**Gigawatt illustration (`11b_perturbation_gw.R`).** Puts the responses on the observed demand of 2016–2018 in two ways. (A) Non-coincident, `perturbation_gw.csv`: each BA's percentage response from `perturbation_sensitivity.csv` applied to the BA's observed mean demand in its own peak hours (top 1%, as in script 11) and summer hours, summed over the region's BAs. (B) Coincident, `perturbation_coincident.csv`: each BA's hourly warming factor exp(b_C ΔCDH + b_H ΔHDH), from the fitted coefficients and the BA-hour degree-hour changes of the intermediate, applied to the BA's observed demand in that hour, the BAs added at the same UTC hour over the hours they all cover; reported per year and averaged: the change over the observed regional peak window (top 1% of hours of the observed regional sum within each year) and the change in the regional maximum. `table_perturbation_gw.tex` shows both at +2 °C. The cross-product differences in peak demand are also expressed as an illustrative capacity-payment equivalent at $100 per kW-year (PJM's 2025/2026 auction cleared at $269.92 per MW-day of unforced capacity, $98.5 per kW-year); this is neither a capital cost nor a welfare loss. Needs the outputs of 01b and 11 and the intermediate.

**Bootstrap intervals (`11c_perturbation_bootstrap.R`).** Refits every BA × product Weather Model on resampled calendar blocks and recomputes the +1/+2 °C responses, so that the differences between products get 95% percentile intervals. Within each year the local calendar is cut into blocks of L weeks; a draw assigns to every block position and year slot a source year drawn with replacement from 2016–2018, the same assignment for all BAs and products, which preserves the seasonal coverage and the dependence across BAs and products. L = 1 (300 draws) is the main setting, L = 2 and 4 (150 draws each) the sensitivity. Refits use the full-sample model matrix (spline knots fixed) on the resampled rows and are evaluated on all hours; the draws are generated from a fixed seed in the parent process, so results do not depend on the number of cores. With the full sample in place of a draw, the script reproduces the responses of script 11 and the peak-window changes of 11b to 1e-8, and stops otherwise. Outputs: `perturbation_bootstrap.csv` (estimate, interval, bootstrap SD and share of positive draws for each product and pair, quantity, perturbation, region and block length) and `table_perturbation_bootstrap.tex`; the draws go to `output/intermediate/perturbation_bootstrap_draws.RDS`, from which `CH3_BOOT_SUMMARY_ONLY=1` rebuilds the summaries and the table in seconds. Inference is conditional on the three study years.

**Temperature-response specification (`11d_response_specification.R`).** Refits the Weather Model with four alternatives on the same matched hours (hours with a complete 24-hour history), regions, calendar controls and leave-one-year-out splits: the preceding 24 hours' mean degree hours added; hinges at 17 and at 16 °C; a piecewise-linear response with knots at 16 and 18 °C. All degree hours come from the intermediate (cell-level, thresholds 18, 17, 16). For each specification and product: fold-averaged out-of-sample RMSE, Diebold-Mariano tests on weekly means (ERA5-Land vs. NARR and vs. MERRA2), and the summer response to +1/+2 °C with every temperature term shifted, lagged terms included; responses are reported where the thresholds allow (+1 and +2 °C for the baseline and lag specifications, +1 °C for the 17 °C hinge). The table also gives each specification's RMSE relative to the baseline's (mean of the three products): every alternative fits better out of sample than the baseline, the lag specification by 10–16% in the East and ERCOT and 4–10% in the West (in 29–31 of 31 BAs for each product), the lower hinges and the two-knot response by 1–6%. With the baseline terms it reproduces the fold-averaged RMSE of script 03 within 0.8% (the first day of 2016 is dropped and ERA5-Land's reconstruction differs slightly from the archived inputs). For the baseline and lag specifications it also puts the hourly warming factors of the full-sample fits on the observed demand as script 11b does (coincident peak window, annual maximum, summer energy; BAs added at the same UTC hour, per year and as the mean of years), on its own hours, so that the gigawatt contrast of Section 4.3 can be compared across the two specifications; its baseline reproduces 11b's Eastern +2 °C peak-window contrast closely (checked, tolerance 0.5 GW). Outputs: `response_specification.csv`, `response_specification_by_ba.csv`, `response_specification_fit_vs_contrast.csv` (by BA, the lag specification's percentage RMSE reduction for ERA5-Land and NARR and the change in their summer response contrast, with the Spearman correlation across BAs quoted in Section 4.5), `response_specification_gw.csv` (by specification, product, warming and year), `table_response_specification.tex` (first panel: fit under all five specifications; second panel: the warming responses and the Eastern peak-window contrast under the baseline and lag specifications only, the two that can be shifted by one and two degrees; the 17 °C hinge's +1 °C response is in the CSV and quoted in the text).

### Out-of-period validation (script 12 and `code/later_period/`)

`12_later_period.R` tests whether the product ranking holds on data outside 2016–2018. It reads the 2019–2020 inputs in `data/later_period/` (Zenodo archive) and the aligned sample, and evaluates the Weather Model in two ways:

- **Extended cross-validation.** The leave-one-year-out cross-validation of script 03 is repeated on the sample extended by the later period (folds 2016, …, 2020). The new folds are 2019 and 2020.
- **Frozen models.** Each BA × product model fitted on the aligned 2016–2018 sample, exactly as in the main analysis, forecasts the later period. Errors are reported as they are and level-adjusted, that is, after removing each BA's mean error within a year and demand release.

The primary window is January 2019 to June 2020 in local time. Its demand comes from one release, cleaned with the method of the main analysis's release. The extended window adds July–December 2020 from the 2025 release. Diebold-Mariano tests use weekly mean loss differentials, as in script 04.

**Gates.** The script stops unless:
1. its local-time and trend columns, applied to the sample's own UTC hours, equal the sample's;
2. each later-period product's hour-to-hour temperature changes line up with ERA5-Land's at lag 0;
3. its cross-validation code, restricted to 2016–2018, reproduces `cv_results_all.csv` of script 03.

**Outputs** (`output/tables/`): `later_summary.csv` (one row per product pair, evaluation and window, with the number of BAs with lower RMSE, the regional RMSE differences and the significant Diebold-Mariano results; the windows include 2019 alone, the halves of 2020, and the extended window without East BA 13, see below), `table_later_period.tex`, `later_cv_by_ba.csv`, `later_cv_dm.csv`, `later_cv_seasonal.csv`, `later_frozen_by_ba.csv`, `later_frozen_summary.csv`, `later_frozen_dm.csv`, `later_timing_check.csv`, `later_weather_by_year.csv` and `later_demand_changes.csv` (year-on-year changes in mean log demand by BA and half-year). The hourly residuals go to `output/intermediate/`, which is not tracked.

**Products.** `LATER_PRODUCTS` in `00_setup.R` lists the products with later-period inputs, all three; the script evaluates every pair.

**Building the inputs** (`code/later_period/`, run by hand in this order; not part of `run_all.sh`):

1. `bash code/later_period/1_download_public.sh` downloads NARR `air.2m.YYYY.nc` for 2015–2020 from NOAA PSL and versions 1.2 and 1.4 of the cleaned EIA-930 demand from Zenodo, which it checks against Zenodo's MD5 sums. No account is needed.
2. `python3 code/later_period/1b_download_era5land.py 2019 2020` downloads the ERA5-Land monthly files with the request used for 2016–2018. It needs `cdsapi` and a Copernicus CDS key.
3. `python3 code/later_period/1c_download_merra2.py 2019-01-01 2020-12-31` downloads the 731 MERRA2 daily subsets (190 MB, about 4 minutes) through NASA's Earthdata Cloud OPeNDAP service, after `python3 code/later_period/1c_download_merra2.py validation` for twelve validation days of 2016–2018. It needs `requests` and a NASA Earthdata login in `~/.netrc`, with the application "NASA GESDISC DATA ARCHIVE" approved in the Earthdata profile.
4. `Rscript code/later_period/2_build_demand.R` builds the demand of the 31 regions. It stops unless the same code reproduces the sample's demand from `release_2019_Oct` and unless `release_2020_Oct` provides every constituent of the sample. It writes `later_demand_constituents.csv`, the constituents each release provides with their coverage, mean demand and share of zero hours: the 2025 release omits NSB (New Smyrna Beach, a constituent of East BA 13, about 0.5% of its demand) and reports AEC (East BA 1) as zero from September 2021, outside the window used here. Script 12 therefore also reports the extended-window results without East BA 13.
5. `Rscript code/later_period/3_build_weather.R validate narr era5 merra2` builds the three weather series (the NARR and MERRA2 parts take minutes, the ERA5-Land part about an hour). It first rebuilds the analysis period from the raw files and stops unless that matches the sample.

Steps 4 and 5 need the outputs of 00b and 01b. Step 5 also needs the 2016–2018 ERA5-Land files for its validation, and the NARR weight file `data/cells/narr_popweight.RDS`, which is available on request (for MERRA2, `merra2_popweight.RDS`). The ERA5-Land weights are built from the archived population grid and polygons and equal those of script 11.

**Validation of the inputs** (2026-11-06; `later_demand_release_checks.csv`, `later_weather_rebuild_validation.csv`):
- **Demand.** Summed with this code, `release_2019_Oct` equals the sample's demand in all 815,165 BA-hours. Over 2016–2018, the regional means of `release_2019_Oct` and `release_2020_Oct` agree within 0.4%.
- **NARR.** Rebuilt from the raw 2015–2018 files, the series equals the sample's time-corrected NARR degree hours in all 815,165 BA-hours, to 2e-14. This confirms the one-hour correction of `01_load_data.R` independently of the archived series.
- **ERA5-Land.** Four rebuilt months of 2016–2018 match the sample to 0.0002–0.0006 degree-hours on average and 0.017 at most, within the tolerance of script 11.
- **MERRA2.** Twelve days of 2016–2018 retrieved through the same service as the later period, plus the one surviving file of the original download, reproduce the sample exactly (9,475 BA-hours, to 2e-14).
- **Raw NARR files.** The 2018 and 2019 files used here were downloaded in January 2020. NOAA's current files hold identical data in all 282 million values of each file; only one global attribute differs.

## What Each Script Does

### 00_setup.R
- Loads all required R packages
- Sets every input path (the `data/` layout, with environment-variable overrides) and the output paths
- Defines model formulas (Baseline, Weather, Climate)
- Defines dataset metadata (resolution, source, etc.)
- Sets plotting theme and color scheme
- **Important**: every input path (`DATA_PATHS`, `SHAPE_FILES`, `POP_FILE`, `ERA5LAND_DIR`, `COARSEN3X_DIR`, `COARSEN5X_DIR`, `CELL_FILES`, `LATER_FILES`, `LATER_RAW_DIR`) is defined here; see *Paths and environment variables* above. Sourced automatically by every script; run on its own to check that the inputs are in place.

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
- Moves every NARR weather value one hour earlier. NARR's 3-hourly analyses are valid at 00, 03, …, 21 UTC, but the archived NARR series stores them one hour late (it passes exactly through the 3-hourly values at 01, 04, …, 22 UTC and ends at 22:00 UTC on 2018-12-31, after the last analysis at 21:00)
- Recomputes the local-time columns of West BA 1 (El Paso Electric) in Mountain time (`set_local_time()` in `functions.R`); the original preprocessing gave it the Central time zone of its polygon centroid
- Timing check: for every region, the correlation between each product's hour-to-hour temperature changes and ERA5-Land's, averaged over BAs, must peak at lag 0, otherwise the script stops (a product misdated by one hour peaks at ±1 h)
- Writes the evidence for both corrections to `tables/narr_timing_audit.csv` (see *NARR timing audit* under *Verification*)
- Validates column names, checks for missing values
- Prints summary statistics for temperature variables
- Saves consolidated `ALL_DATA` list to `output/all_data.RDS`

### 01b_align_samples.R (NEW -- methodology fix)
- **Key improvement**: The products' samples differ slightly at the edges (after the timing correction NARR ends at 21:00 UTC on 2018-12-31, ERA5-Land and MERRA2 at 23:00). This restricts each BA to the intersection of hours present in all 3 datasets, ensuring the baseline R² is exactly identical, and stops if the three products' rows do not line up exactly (later scripts pair them row by row).
- Also loads the BA-specific optimal spline degrees of freedom from the published Roberts et al. (2022) paper (`splines_opt_e.RDS`, `splines_opt_w.RDS`)
- Outputs: `output/all_data_aligned.RDS`, `output/splines_optimal.RDS`

### 01c_temp_comparison.R (NEW -- temperature comparison)
- **Key improvement**: Direct comparison of temperature data across datasets before demand modeling results
- Correlations of the residualized series: each product's temperature, CDH and HDH regressed on the demand model's calendar controls (trend and the interacted splines), then correlated across products per BA, with residual-SD ratios (`temp_residual_correlations.csv`, `temp_residual_summary.csv`); the raw hourly correlations are dominated by the diurnal and seasonal cycles
- Per-BA summary statistics: mean, std, min, max temperature, for all 31 BAs (East, West, ERCOT)
- Pairwise correlations between datasets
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
- **Note**: Computationally intensive (1–2 hours) because optimal spline models have 563–1,963 parameters each. The optimal degrees of freedom were tuned by Roberts et al. on NARR-based inputs, so if anything they favour NARR. There is no optimal set for ERCOT

### 03_cross_validation.R (NEW analysis)
- **Key improvement**: The original only did cross-validation for BA1. This extends to all 31 BAs.
- Leave-one-year-out CV (3 folds: 2016, 2017, 2018)
- Reports out-of-sample R² and RMSE for Weather and Climate models
- Compares in-sample vs out-of-sample results, and prints the out-of-sample numbers quoted in the paper (RMSE differences relative to NARR, the number of BAs where ERA5-Land is best, the MWh illustration)
- Outputs: `output/cv_results.RDS`, CSV tables

### 04_diebold_mariano.R (NEW analysis)
- **Key improvement**: Tests whether out-of-sample squared errors differ significantly between datasets
- Implements the Diebold-Mariano (1995) test on leave-one-year-out residuals. The hourly loss differential is strongly autocorrelated (daily and weekly cycles), so it is averaged within calendar weeks (days 1–7, 8–14, … of each left-out year) and the test uses a Newey-West (Bartlett) variance of the weekly means with bandwidth floor(4 (n/100)^(2/9)) = 4 weeks
- Pairwise comparisons: ERA5 vs NARR, MERRA2 vs NARR, ERA5 vs MERRA2, plus a Benjamini-Hochberg correction across the 31 ERA5-Land vs NARR weather-model tests
- Outputs: `output/dm_results.RDS`, `tables/dm_tests_all.csv`, `tables/dm_bh_correction.csv`

### 04b_dm_bandwidth_sensitivity.R (NEW analysis)
- Repeats the ERA5-Land vs NARR and ERA5-Land vs MERRA2 tests (Weather Model, all 31 BAs) with other treatments of serial correlation: hourly series with Newey-West bandwidths of 29 hours (floor(n^(1/3)), the earlier specification), one week, two weeks and 30 days, daily means, and the weekly means of the main test
- Outputs: `tables/dm_bandwidth_sensitivity.csv` (significant wins by variant and region), `tables/dm_bandwidth_sensitivity_detail.csv`

### 05_seasonal_analysis.R (NEW analysis)
- Decomposes out-of-sample performance by season (Winter/Spring/Summer/Fall)
- Uses leave-one-year-out predictions (not in-sample)
- Reports RMSE by season, region, and dataset
- Outputs: `output/seasonal_results.RDS`, CSV summary tables

### 06_summary_tables.R
- Generates LaTeX-formatted tables. Those the paper includes are `table2_r2_{east,west}_{weather,climate}.tex` (in-sample R² by BA), `table_cv_summary.tex` (out-of-sample R²), `table_dm_summary_main.tex` (DM test summary) and `table4_seasonal_rmse.tex` (seasonal out-of-sample RMSE). The paper's Table 1 (dataset characteristics) is typed in `paper.tex`; `table1_datasets.tex` and `table3_dm_summary.tex` are not used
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
- Spline DF sensitivity: in-sample adjusted R² of ERA5-Land and NARR for every Eastern BA with hour-of-day and hour-of-year spline df each in {4,…,8} (375 BA × df combinations, fitted in parallel); `tables/robustness_spline_df.csv`
- Peak vs off-peak hours: compares in-sample RMSE during hours 11–20 with other hours (not reported in the paper; the paper's subsample results are out-of-sample)
- Residual autocorrelation: reports the AR(1) correlation of residuals (motivates the HAC treatment in the DM tests)
- Outputs: `output/robustness_results.RDS`, CSV tables

### functions.R
- `RMSE_R2_log_v1()`: Out-of-sample RMSE and R² for log-demand models
- `calc_insample_r2()`: In-sample R² for all BAs
- `cv_r2_one_ba()` / `cv_r2_all_bas()`: Cross-validation functions
- `heldout_resid()`: Leave-one-year-out residuals of one BA, with each hour's calendar week and day
- `dm_test()` / `dm_test_ba()`: Diebold-Mariano test (weekly means by default; hourly with an explicit bandwidth for 04b)
- `get_season()` / `seasonal_r2()`: Seasonal decomposition helpers (winter = December–February, spring = March–May, summer = June–August, fall = September–November, local months)
- `set_local_time()`: Recomputes a BA's local-time columns from UTC (used for El Paso Electric, West BA 1)
- `LCC_CRS`, `read_lcc()`, `simplify_for_display()`: Map helpers for 07b and 09 (package sf): the archived polygons projected to the Lambert Conformal Conic of the original shapefiles, and the display geometry (parts under 25 km² dropped, outlines simplified with a 1 km tolerance)

## How to cite

Please cite the paper and the Zenodo data archive (doi:10.5281/zenodo.24982859). GitHub's "Cite this repository" button, generated from `CITATION.cff`, gives the citation in APA and BibTeX; it will point to the journal article once the paper is published.

## Licence

- **Code:** MIT licence (`LICENSE`), for everything in this repository except the archived preprocessing scripts in `code/preprocessing/`. Those were written in 2020–2022 for Roberts et al. (2022) and the dissertation and are included unchanged as a record of how the inputs were built; ask the author before reusing them.
- **Derived data on Zenodo:** Creative Commons Attribution 4.0 International (CC BY 4.0), set on the Zenodo record.
- **Paper:** the text and figures of the manuscript are not covered by these licences.
- **Third-party data** keep their own terms (`data/README.md`, "Licences and attribution"). ERA5-Land and ERA5 are licensed CC BY 4.0 by the Copernicus Climate Change Service: the BA-level series of this package contain modified Copernicus Climate Change Service information 2026, and neither the European Commission nor ECMWF is responsible for any use that may be made of the Copernicus information or data it contains.

## Data provenance

See `data/README.md` (file by file) and `code/preprocessing/README.md` (how each file was built). In brief: demand is the cleaned EIA-930 release v1.1 of Ruggles et al. (2020), summed over the constituent BAs of each consolidated region and converted to local time; weather is 2 m temperature from ERA5-Land (Copernicus CDS), NARR (NOAA PSL) and MERRA2 (NASA GES DISC), population-weighted with the NASA SEDAC 2010 U.S. Census Grid; BA polygons are HIFLD Control Areas consolidated by the overlap procedure of Roberts et al. (2022); the BA-specific optimal spline degrees of freedom are those of Roberts et al. (2022). The 2019–2020 inputs of script 12 are built by `code/later_period/` from versions 1.2 and 1.4 of the same demand data set (DOI 10.5281/zenodo.4116327 and 10.5281/zenodo.14768167), NOAA PSL's raw NARR files and ERA5-Land from the Copernicus CDS, with the regions, cells and population weights of the main analysis.

## Required R Packages

```r
install.packages(c(
  "tidyverse", "data.table", "lubridate",   # splines ships with base R
  "ggplot2", "gridExtra", "foreach", "doParallel",
  "xtable", "patchwork", "sf",
  "terra", "ncdf4"           # needed for the coarsening (10, 10b, 10c) and perturbation (11) scripts
))
```

The download scripts are Python 3: `cdsapi` and `xarray` for ERA5-Land (`code/preprocessing/6_era5land_python/`, `code/later_period/1b_download_era5land.py`) and `requests` for MERRA2 (`code/later_period/1c_download_merra2.py`). `code/later_period/3_build_weather.R` uses `terra`, `ncdf4` and `sf`.

## New Analyses Added (vs. Dissertation Chapter 3)

1. **Sample alignment** -- Restricts to identical observations across all 3 datasets (fixes subtle sample-size differences)
2. **Optimal spline comparison** -- Uses published BA-specific optimal splines instead of fixed df=5
3. **Marginal weather contribution metric** -- "% of unexplained variance closed" better communicates dataset differences
4. **Cross-validation for all BAs** -- Original only did CV for BA1
5. **Diebold-Mariano tests** -- Statistical significance of forecast differences
6. **Seasonal decomposition** -- Which season drives ERA5's advantage?
7. **Peak vs off-peak analysis** -- Does dataset choice matter more during peak demand? (in-sample; not reported in the paper)
8. **Spline sensitivity** -- Results robust to spline DF choice (all 15 Eastern BAs)
9. **ERCOT unified analysis** -- All three datasets compared for ERCOT
10. **Proper summary tables** -- LaTeX-ready tables (original only had figures)
11. **CDH/HDH coefficient comparison** -- Do datasets imply different temperature sensitivity? (fitted coefficients per BA and product in `perturbation_sensitivity.csv`, script 11)
12. **Model-implied perturbation analysis** -- Uniform +1°C/+2°C perturbation of grid-cell temperatures (degree hours recomputed per cell, validated against the aligned BA data) through fitted demand models quantifies how dataset choice affects model-implied demand sensitivity to warming, with paired cross-product differences and leave-one-year-out stability checks
13. **Gigawatt illustration** -- The warming responses applied to observed peak-hour and summer demand, in GW and TWh, with an illustrative capacity value (script 11b)
14. **Out-of-period validation** -- all three products on January 2019–June 2020, outside the estimation period: forecasts by the 2016–2018 models (errors as they are, 2019 alone, level-adjusted) and extended cross-validation (script 12; inputs built by `code/later_period/`)
15. **Coincident peak demand** -- hourly warming factors on observed demand, BAs added at the same hour: changes in the observed regional peak window and in the regional maximum (script 11b)
16. **Block-bootstrap intervals** -- for the warming responses and, above all, the differences between products (script 11c)
17. **Temperature-response specifications** -- lagged exposure, other hinges and a two-knot response: fit ranking and warming contrasts (script 11d)
18. **Residualized temperature comparison** -- cross-product correlations after the calendar controls (script 01c)
