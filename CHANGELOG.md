# Chapter 3 Publication — Change Log

This file tracks all edits made to convert Chapter 3 from dissertation format to a standalone journal article.

---

## [Unreleased]

### 2026-11-06 — Out-of-period validation on 2019–2020 and a gigawatt illustration

Two additions before submission. No result of the 2016–2018 analysis changes.

- **Out-of-period validation (new script `12_later_period.R`, paper Sections 3.4 and 4.5, Table 7).** The Weather Model is evaluated on January 2019–June 2020, which the main analysis does not use, for all three products.
  - **ERA5-Land vs. NARR.** Extended cross-validation, new held-out folds 2019 and January–June 2020: ERA5-Land has the lower RMSE in 27 of 31 BAs; its RMSE is 10.0% / 3.3% / 18.2% below NARR's (East / West / ERCOT), against 9.8% / 3.4% / 17.7% in the main analysis; Diebold-Mariano tests favor ERA5-Land significantly in 21 BAs and NARR in none. Forecasts by the 2016–2018 models, errors as they are: 25 of 31 BAs; 5.1% / 1.3% / 19.2%; significant for ERA5-Land in 13 BAs and for NARR in 4 (PJM and three Western BAs); the models over-predict 2019–2020 demand, and these level errors make up a third to a half of the mean squared error in the East and West. The same forecasts with each BA's mean error within a year removed: 30 of 31 BAs; 11.2% / 2.8% / 19.4%; 22 significant, NARR none.
  - **ERA5-Land vs. MERRA2.** New folds: 31 of 31 BAs; 9.2% / 4.3% / 14.2%; 29 significant, MERRA2 none. Forecasts: 30 of 31 (31 level-adjusted); 26 (28) significant, MERRA2 significant in one Western BA before level adjustment.
  - **NARR vs. MERRA2.** NARR's narrow lead within 2016–2018 (24 of 31; 15 vs. 2 significant) does not persist: in the new folds NARR leads in 17 of 31 BAs, the regional RMSEs differ by +0.9% / −1.1% / +4.8% (NARR relative to MERRA2), and the tests split 8 vs. 5; forecasts 20 of 31 (19 level-adjusted). The paper now says that the two are effectively tied outside the estimation period.
  - Extending the window to December 2020 with the 2025 demand release changes little (ERA5-Land ahead of NARR in 28 of 31 and of MERRA2 in 31 of 31 in the new folds).
- **Inputs for 2019–2020 (`code/later_period/`, `data/later_period/`).** New scripts download the public sources and build BA-level demand, NARR, ERA5-Land and MERRA2 series with the regions, cells and population weights of the main analysis. Each first reproduces the analysis sample:
  - demand from `release_2019_Oct` equals the sample's in all 815,165 BA-hours;
  - NARR rebuilt from the raw 2015–2018 files equals the sample's time-corrected series in all 815,165 BA-hours to 2e-14, which confirms the one-hour correction independently of the archived series;
  - four rebuilt months of ERA5-Land match within the tolerance of script 11, and the weights built from the archived population grid and polygons equal those of script 11;
  - MERRA2 for twelve days of 2016–2018, retrieved through NASA's Earthdata Cloud OPeNDAP service like the later period, plus the surviving file of the original download, equals the sample's series exactly (9,475 BA-hours, to 2e-14).

  The raw 2018 and 2019 NARR files on disk, downloaded in January 2020, hold the same data as NOAA's current files. The four BA-level files are in the Zenodo archive (now 36 files with checksums, 181 MB zipped), so script 12 runs from the archive. Rebuilding the NARR and MERRA2 series needs the two weight files in `data/cells/`, which stay available on request for now.
- **Gates in script 12.** It stops unless its calendar and trend columns reproduce the sample's, the later NARR series lines up with ERA5-Land at lag 0, and its cross-validation code restricted to 2016–2018 reproduces `cv_results_all.csv`. All pass.
- **Gigawatt illustration (new script `11b_perturbation_gw.R`, paper Section 4.8).** Each BA's percentage response to warming is applied to its observed demand in the same hours. At +2°C, the Eastern BAs' peak-hour demand of 524 GW rises by 41.6 GW with ERA5-Land, 40.4 GW with MERRA2 and 37.6 GW with NARR. The 4.0 GW difference between ERA5-Land and NARR corresponds to about $0.4 billion per year at $100 per kW-year, close to PJM's 2025/2026 capacity price ($269.92 per MW-day). An earlier back-of-envelope figure of 4.5 GW used each product's own predicted baseline; the script uses observed demand for all products.
- **Paper.** Abstract, introduction, discussion, conclusion and the availability statement mention both additions, including that NARR and MERRA2 are effectively tied in 2019–2020. The caveat on the sample period and the future-work sentence are updated. Two references added (Auffhammer, Baylis and Hausman 2017; PJM 2025). Dollar amounts are set in math mode, because the text-mode dollar sign takes a bitmap font on this TeX installation. The paper compiles without warnings: 46 pages.
- **`00_setup.R`** defines `LATER_DIR`, `LATER_RAW_DIR`, `LATER_YEARS`, `LATER_PRODUCTS` and `LATER_FILES`, and its input check now covers the later-period files. **`run_all.sh`** runs script 12 in the core analysis and 11b after 11.
- **From-scratch test (2026-11-06).** A clean copy of the repository files with all outputs deleted and the Zenodo archive unzipped ran all 23 scripts without errors (00_setup, 12 and 11b again after the MERRA2 input was added). Of 103 regenerated outputs, 74 are byte-identical to the repository's, `perturbation_validation.csv` differs only in its run timestamp, 10 tables only in the xtable date comment, and the 18 figures are pixel-identical at 150 dpi; the paper compiled from them has identical text. Details in `README.md`, *Verification*.

### 2026-11-04 — Ninth-pass review: timing audit and claim scope

- **Held-out ranking (Section 4.2).** "The ranking ERA5-Land > NARR > MERRA2 is preserved in held-out evaluation" was too broad. In ERCOT's climate model, MERRA2's held-out R² exceeds NARR's by 0.00005 (0.914869 vs. 0.914822). The sentence now says:
  - ERA5-Land remains highest in each regional average;
  - NARR generally exceeds MERRA2;
  - the two are effectively tied in ERCOT's climate model.

  The Conclusion's ranking sentence now refers to ERA5-Land's lead and notes that NARR's lead over MERRA2 is narrow.
- **NARR timing audit.** `01_load_data.R` now writes `tables/narr_timing_audit.csv`, which records:
  - the anchor-phase errors: within 1.3e-9 °C from the 01, 04, …, 22 UTC hours and 0.7–1.0 °C from the other two phases;
  - the last archived hour;
  - the lag correlations with ERA5-Land before and after the shift, with the number of BAs peaking at each lag. NARR peaked at +1 h in 31 of 31 BAs before the shift and at 0 in 31 of 31 after it. MERRA2 peaks at 0 in 30 of 31; in West BA 4 the correlations are 0.874 at −1 h and 0.869 at 0;
  - West BA 1's UTC offsets before and after the El Paso correction.

  `all_data.RDS` is unchanged byte for byte.
- **Raw-file cross-check.** The new script `code/audit/narr_timing_rawcheck.R` is run by hand, because it needs a raw NOAA file and the request-only cell file. It sampled 25 cells at random. For every one, the archived values stamped 01, 04, 07 and 10 UTC on 2016-01-01 equal a grid cell's analyses at 00, 03, 06 and 09 UTC in the raw `air.2m.2016.nc` exactly. None matches at the analysis times themselves. The results are in `tables/narr_timing_rawcheck.csv`.
- **Paper, data section.** It now states that the archived NARR series was found to be one hour late and was corrected, with the lag evidence. Section 3.3 states that El Paso Electric's calendar variables are recomputed in Mountain time.
- **Availability wording.** Until the repository and the Zenodo archive are public, `README.md` and the paper's last availability sentence use future or conditional wording.
- **Perturbation gate.** Script 11's gate now also requires unique (BA, hour) keys in the aligned data and in the reconstruction (new `keys_unique` column). With unique keys, the coverage check means every aligned BA-hour is matched exactly once. The key sets need not be equal: the reconstruction covers every hour of 2016–2018, including 715 BA-hours outside the aligned sample, which are not used. Stage 2 was rerun: all nine gates pass, and every output is unchanged except `perturbation_validation.csv`.
- **References.** BibTeX now keeps the capitals in "Pakistan" and "North American Regional Reanalysis".
- The paper compiles without warnings: 41 pages, all fonts embedded.

### 2026-11-03 — From-scratch replication test after the code review

- **Setup.** Commit `8d27633`, the head of `main` on GitHub, was cloned into an empty folder, and all outputs and `paper.pdf` were deleted. The Zenodo archive was unzipped into `data/` (all 32 SHA-256 checksums match), and the ERA5-Land and cell-level folders were linked in.
- **Run.** With no `CH3_*` variables set, all 21 scripts ran without errors in 147 minutes, and the paper compiled without errors or warnings (41 pages, all fonts embedded).
- **Comparison with the committed outputs** (90 files; none missing, none extra):
  - 61 are byte-identical, including every CSV and RDS file except `perturbation_validation.csv`, which differs only in its run timestamp;
  - 10 tables differ only in the xtable date comment;
  - the 18 PDF figures have identical text and pixel-identical rendering at 150 dpi, and differ only in the embedded creation date;
  - the compiled paper's text is identical except the date on the title page.
- **Peak memory** was measured for every script; the README's timing table now covers all runs.

### 2026-11-02 — Code review fixes

A review of all 22 analysis scripts, with every significant finding verified, found two data errors in the archived inputs, a significance test that understated uncertainty, and a set of presentation and documentation problems. All are fixed. The full pipeline was rerun (`bash run_all.sh all`, 147 minutes, no errors) and every number in the paper updated.

- **NARR time stamps (data error).** The archived NARR series, both the BA files and `cells/narr_temp_by_cell.RDS`, are stored one hour late. Three checks show this:
  - re-interpolating from the 01, 04, …, 22 UTC hours reproduces the series to 1e-9 °C in all 31 BAs, while NARR's analyses are at 00, 03, …, 21;
  - the series ends at 22:00 UTC on 2018-12-31, one hour after the last analysis in the raw file;
  - its hourly changes line up with ERA5-Land's at a one-hour lag (MERRA2's at none).

  A one-hour-old temperature fits demand better, so the error flattered NARR. `01_load_data.R` and script 11 now move NARR one hour earlier. `01_load_data.R` also stops unless every product's hour-to-hour temperature changes line up with ERA5-Land's at lag 0.
- **El Paso Electric (West BA 1)** had its local-time columns in Central time, the zone of its polygon centroid. They are now recomputed in Mountain time by `set_local_time()` in `functions.R`, in 01 and in 10, 10b and 10c.
- **Diebold-Mariano tests.** The hourly loss differential is strongly autocorrelated: for ERA5-Land vs. NARR, the median autocorrelation is 0.89 at one hour, 0.39 at one day and 0.11 at one week. The 29-hour Newey-West window therefore understated uncertainty.
  - The main test now averages the loss differential within calendar weeks and uses a Newey-West variance of the weekly means (bandwidth 4 weeks).
  - 04b reports the hourly 29-hour, 1-week, 2-week and 30-day variants and daily means, and writes `dm_loss_autocorrelation.csv`.
- **Results after the fixes** (old values in brackets):
  - **Held-out fit:** ERA5-Land best in 28 of 31 BAs [25]; RMSE 9.8% / 3.4% / 17.7% below NARR's [5.7 / 2.0 / 13.6]; East illustration about 150 MWh per BA-hour [85].
  - **In-sample fit:** ERA5-Land highest in all 15 Western BAs [NARR led in 5]; East NARR average 0.909 [0.917, which was also a rounding error for 0.916].
  - **DM tests (weekly):** ERA5-Land significantly better than NARR in 26 of 31 BAs (15 East, 10 West, ERCOT) and NARR in none [23 and 2 with the 29-hour window]; Benjamini-Hochberg keeps 25 of 26.
  - **Temperature comparison:** ERA5-Land–NARR correlations 0.989 / 0.988 / 0.986 [0.984]; mean absolute differences 1.1 / 1.3 / 1.3 °C [1.3 / 1.5]. ERCOT is now included.
  - **Warming responses:** +1°C summer spreads 0.50 / 0.37 / 0.63 points [0.38 / 0.43 / 0.51]; +2°C spreads 1.04 / 0.76 / 1.29. The orderings are unchanged: ERA5-Land largest in the East and ERCOT, NARR in the West. ERA5-Land's CDH coefficient now exceeds NARR's in all 15 Eastern BAs [14]. Paired ERA5-Land − NARR differences: +0.50 East, −0.09 West [+0.38, −0.15].
  - **NARR vs MERRA2:** NARR's lead is narrow. MERRA2 matches or exceeds NARR in ERCOT's climate model and has lower average held-out RMSE in the Eastern spring and the ERCOT summer; the Discussion says so.
  - **Optimal splines:** same sign as the fixed specification in 15/15 East and 14/15 West; marginal weather contribution for NARR 65.1% East and 45.5% West [68.1, 47.9].
  - **Spline grid:** now all 15 Eastern BAs × 25 combinations; ERA5-Land is ahead in all 375 [the earlier single-BA grid, of the smallest BA, had 5 negatives].
  - **Extreme temperatures:** East cold −0.011, mild and hot −0.007, West hot −0.005. A new robustness sentence defines the regimes by other products' temperatures and by the three-product mean (`extreme_temp_reference_sensitivity.csv`).
  - **Coarsening:** the ERA5-Land arms are unchanged; against NARR the 0.3° arm wins 11 of 15 Western BAs [10], native 12 [9]. The gaps are restated against NARR (0.3°) and MERRA2 (0.5°).
- **Text corrections:**
  - the population weighting is described accurately: counts summed over 32 × 32 blocks (about 0.27°) and interpolated bilinearly onto each grid;
  - the coarsening conclusion is qualified, since all arms share that population surface;
  - Figure 1's caption now says pooled BA-hours;
  - season definitions are added, and Table 8's caption gives the summer and winter months;
  - the tuning of the optimal splines on NARR-based data is disclosed;
  - the reconstruction-error bound now says CDH and HDH pooled;
  - peak-hour spreads are stated instead of "similar".
- **Figures and tables:**
  - fonts are embedded (the default `pdf()` device left Helvetica and Symbol unembedded), via `save_fig()` with `cairo_pdf`;
  - Figure 9 uses the standard dataset colours;
  - Figure 5's bars are sorted within each panel, with the ERCOT statistic in the subtitle;
  - Figure 11 has one legend;
  - the correlation heatmap says "ERA5-Land", and the seasonal heatmap keeps signs on values that round to zero;
  - the Taylor diagram gains an ERCOT panel and labelled correlation rays;
  - Table 9 lists every constituent's region;
  - the coarsening table prints minus signs.
- **Code safety:**
  - 01b checks that the three products' rows line up;
  - script 11's gate checks every BA, with tolerances of 1e-9 for NARR and MERRA2, and deletes a stale validation file at start-up;
  - the Table 6 code stops on missing results instead of printing hard-coded ERCOT counts, and counts wins explicitly;
  - script 03 prints the held-out numbers quoted in the paper;
  - an always-true check (08) and dead code (07) are removed;
  - the coarsening Python script skips only up-to-date outputs.
- **Paper:** 41 pages. The abstract was trimmed so the JEL codes stay on page 1.

### 2026-11-02 — Eighth-pass review

The review found no numerical mismatch; its three requested changes and one polish item are done:
1. **Release and availability:**
   - **Repository:** created at <https://github.com/Sisihawaii/reanalysis-temperature-demand>, private until submission. The first commit holds the state before this pass.
   - **Paper:** the availability statement gives the real repository URL and says the code "will be made public" and the BA inputs "will be archived" on Zenodo (DOI to be added once the record is reserved). This replaces the literal `USERNAME/REPOSITORY` and `zenodo.XXXXXXX` placeholders.
   - **Cell files:** the cell-level NARR/MERRA2 files stay private by decision, and the paper and READMEs now say so plainly: available on request; without them, script 11 cannot be rerun. The README no longer calls them "too large for the archive" (Zenodo allows 50 GB per record).
   - **MERRA-2 source:** the surviving file for 2016-01-01 identifies the collection as `M2I1NXASM` (`inst1_2d_asm_Nx`, hourly instantaneous), version 5.12.4, DOI 10.5067/3Z173KIE2TPD. Its metadata records the exact OPeNDAP request, now quoted in `data/README.md`; the paper names the collection.
2. **Retransformation:** a constant factor cancels from each BA's response but not necessarily from the regional totals, which add exponentiated predictions across BAs.
   - Script 11 now saves each model's Duan smearing factor (`smear` in `perturbation_sensitivity.csv`; 1.0006–1.0052) and writes `perturbation_smearing_check.csv`.
   - Weighting the BAs by these factors changes the regional totals by at most 0.0006 percentage points, and the reported summer totals by less than 0.0004 (0.00018 at +1°C, as the review found). The paper and README state this; Duan (1983) is added to the references.
3. **Table 14:** the caption notes that rounded parts may differ from the total by 0.01.
- **Polish:** links are dark blue text instead of colored boxes (`hyperref` `colorlinks`). The longer availability text adds a page (40 pages).
- **Verification:** stage 2 of script 11 was rerun from the saved intermediate. All gates pass, and every other output is byte-identical, apart from the run timestamp in `perturbation_validation.csv` and the figure's creation date. The paper compiles without errors or warnings.
- **Not done (optional new research suggested by the review):** an out-of-period test on post-2018 data, and calendar-block bootstrap intervals for the paired contrasts.

### 2026-10-30 — Presentation fixes

- **Product name:** the paper (97 places), the labels and comments of the analysis scripts, and the README now use the official name "ERA5-Land". The text had said "ERA5-land", while the perturbation tables and Figure 9 already said "ERA5-Land". The archived preprocessing scripts are unchanged. Because "L" is slightly wider than "l", the abstract grew by one line and pushed the JEL codes onto page 2; dropping one "the" from its last sentence brings them back to page 1.
- **Table 2** (`table_temp_summary.tex`, script 01c):
  - Temperatures print with the one decimal they are rounded to ("16.4", not "16.40"; "10.0", not "10.00"), and degree-hours with two.
  - Headers are "Region" and "Dataset", and regions are "East" and "West".
  - The caption states the units and that each entry averages BA-level statistics.
- **Appendix Table 13** (`table4_seasonal_rmse.tex`, script 06) had the same lowercase headers and region names. It now matches the other tables: regions in the order East, West, ERCOT, and products in the order ERA5-Land, NARR, MERRA2.
- **Figures 2 and 3** (script 07): the bars of the left-hand R² difference panel were grey, so ERA5-Land and MERRA2 could not be told apart. `c("ERA5-land" = COLORS["ERA5-land"], …)` named the colors "ERA5-land.ERA5-land", so the fill scale never matched. The bars now use the dataset colors and have a legend.
- **Appendix layout:** Appendix B starts on a new page after Appendix A's two maps. Its heading had sat alone at the bottom of a page, and Appendix A's second map was printed after it. The appendix figures use `[!htbp]`, so consecutive figures can share a page. The paper is 39 pages instead of 40.
- **Regeneration:** scripts 01c, 02, 03, 05, 08b, 06, 07, 07b, 09 and 10b were rerun. A file-by-file comparison with the previous outputs, with the label replaced, finds every other output identical. The only differences are the two tables above, Figures 2 and 3, and the legend order of `fig6_resolution_vs_r2.pdf`, which is not used in the paper. The paper compiles without errors or warnings.

### 2026-10-29 — Seventh-pass review

**ERA5-Land population weights rescaled to sum to one** (found while checking review item 2). ERA5-Land has no values over water. The original ERA5-Land preprocessing, and scripts 10, 10b, 10c and 11, dropped those grid cells but did not rescale the remaining population weights, so every archived ERA5-Land BA series (`temp`, `cdh_18`, `hdh_18`, `climH`, `climC`) was m times the population-weighted mean over the cells with data. m is constant within a BA and ranges from 0.952 to 1 (below 1 in 15 of 31 BAs; mean 0.984 East, 0.996 West, 0.997 ERCOT). NARR and MERRA2 cover every cell (m = 1).
- `01_load_data.R` recovers m exactly from the identity `cdh_18 - hdh_18 = temp - 18 m` (constant to 1e-16 within each BA) and divides it out; m per BA is written to `era5land_weight_mass.csv`. The Zenodo inputs are unchanged. Scripts 10, 10b, 10c and 11 divide by the sum of the weights over the cells with data.
- Unchanged, because the weather terms enter the models linearly: every demand-model result (in-sample and held-out R², RMSE, Diebold-Mariano tests, seasonal and robustness results, coarsening experiment).
- Changed: ERA5-Land temperature levels. The East ERA5-land − NARR mean difference goes from −0.67 to −0.38°C and the mean absolute difference from 1.46 to 1.31°C (West −0.20 → −0.14 and 1.48 → 1.49); Table 2's ERA5-land rows rise by 0.1–0.2°C, and the Taylor diagram's SD ratios change. The extreme-temperature regimes change where the 30°C threshold applies to ERA5-Land temperature: Eastern hot hours range 140–1,601 (was 33–1,414), and the East hot RMSE difference at the 200-hour minimum is −0.005 (was −0.006); all other quoted values are unchanged. Cold-regime and quantile results are unchanged, since the rescaling keeps signs and ranks.
- Perturbation: script 11's gate now compares rescaled with rescaled degree hours and agrees more closely (ERA5-Land mean |error| 0.00045 / 0.00066 / 0.00022, max 0.015 / 0.021 / 0.002 for East / West / ERCOT; previously 0.0013 / 0.0007 / 0.0002 and 0.030 / 0.021 / 0.002). Table 8 changes in one cell (+2°C East ERA5-Land summer, 8.64 → 8.65) and the stability table in one bound (0.24 → 0.25).

**Review items:**
1. Methods: the BA-specific spline degrees of freedom of Roberts et al. (2022) were selected by three-fold leave-one-year-out cross-validation on held-out log-demand RMSE (archived `code/preprocessing/5_optimal_splines/`), not by BIC.
2. Comparable units: with the rescaled weights, ΔCDH − ΔHDH = 1 at +1°C for every product. ERA5-Land's CDH coefficient exceeds NARR's in 14 of 15 Eastern BAs (was "all 15"; Eastern BA 6 flips) and in ERCOT; NARR's exceeds ERA5-Land's in 13 of 15 Western BAs. The East summer ΔCDH range is 0.93–0.95 (was 0.93–0.94). New BA-level diagnostic `perturbation_decomposition.csv` with the retained masses (`m_archived`, `m_recon`) and the fitted coefficients.
3. HDH term: each response is split into CDH and HDH parts by perturbing one term at a time, with the small interaction split equally (new appendix Table 14; `perturbation_decomposition_summary.csv`, `table_perturbation_decomposition.tex`). The HDH part lowers the summer response by about 0.2 pp in the West (a tenth of the CDH part), 0.04–0.06 pp in the East and almost nothing in ERCOT, and differs across products by at most 0.02 pp. The cross-product contrasts therefore come almost entirely from the CDH term, mainly from the coefficients (increments differ by about 2% / 5% / 0.1%, mean coefficients by up to 8% / 20% / 15%). Results and Discussion rewritten accordingly.
4. Availability: the paper states the practical limits (preprocessing archived as run with the original machine paths; the original ERA5-Land daily and MERRA2 download scripts were not preserved). SHA-256 checksums of the four cell-level files are in `data/README.md`, also inside the Zenodo zip. The GitHub/Zenodo placeholders and the decision on the cell files remain on the personal checklist, which now recommends a second Zenodo record.
5. The across-BA standard errors are described as descriptive in the text and in the appendix table (title "Cross-BA variation and year-refit stability", column "descriptive SE").

**Polish:** abstract shortened from about 245 to 160 words so that it, the keywords and the JEL codes fit on page 1; reconstruction tolerance stated as upper bounds (mean below 0.0007, maximum below 0.021); float-only pages top-aligned, which removes the large gap above the last appendix table. The optional out-of-period test was not run (it needs post-2018 weather for all three products).

**Clean-room test:** the files git would track were copied into an empty folder and all outputs and `paper.pdf` were deleted. The Zenodo archive was unzipped into `data/` (all 32 checksums match), and scripts 00b–11 ran with no `CH3_*` variable set. Every script ran without errors, and the paper compiles without errors or warnings: 40 pages, with the abstract, keywords and JEL codes on page 1. Against the outputs from before the rescaling:
- 62 files are identical or equal up to floating-point rounding (largest relative difference 3e-11). These include every model-fit, Diebold-Mariano, seasonal, robustness and coarsening result.
- 21 changed as intended (temperature levels, extreme-temperature regimes, perturbation).
- 4 are new.

The regenerated outputs replace those in `output/`, and the numbers the paper quotes from the changed files were checked against them. README *Verification* and the run-time table were updated: the run times now span both clean-room tests, and this run was roughly twice as slow in 02b and 10c because of background load.

**Backup:** `output/legacy/snapshot_2026-10-29_before_seventh_pass.tar.gz` (ignored) holds the tracked files as they were before this pass.

### 2026-10-29 — Author email

Corrected the author email on the title page of `paper.tex` to sisiz@hawaii.edu.

### 2026-10-28 — Sixth-pass re-check and clean-room replication test

**Sixth Codex review re-checked against the current code and paper:** all acceptance checks hold. All 9 validation gates pass, each product has 31 correctly identified BAs with full hour coverage, and the sensitivity file has 186 rows with 15 Western ERA5-Land BAs per shift. Table 8, Figure 9 and the text agree with the CSVs, and the paired and year-refit numbers are visible. Figure 9 is ordered within each region, no resolution-causal claim remains, and regional totals use each window's own predicted baseline.

**Paper:**
- Results: the +1°C regional summer responses and spreads are now quoted to two decimals, as in Table 8. The West NARR value had been rounded from the table's 2.05 to 2.1 (true value 2.048), which made the quoted values imply a 0.5 pp West spread instead of 0.43
- Figure 9 caption states that BAs are ordered by the cross-product spread of their summer response
- Code and data availability: mentions the master script, and no longer says the Zenodo inputs regenerate every table and figure (the coarsening and perturbation results also need the ERA5-Land and cell-level files)

**Replication package:**
- New `run_all.sh`: core mode runs scripts 00b–09, `all` adds 10c, 10, 10b and 11; console logs go to `logs/` (ignored)
- README: running order rewritten as a table of each script's true dependencies (02b, 03, 07b and 08 read script 02's output, 09 reads 01c's, and 07b was missing), with measured run times and peak memory; new Verification section; script 11 stage times and gate wording updated; package list without the unused `viridis` and the base package `splines`
- `data/README.md` and `code/preprocessing/README.md`: corrected the "every main table and figure" wording and the misattributed ERA5-Land degree-hour check (it is script 11's validation gate; 10c compares model fit, with a maximum held-out R² difference of 0.0001)
- Outputs: `extreme_temp_threshold_sensitivity.csv` replaced by the regenerated file (same values, row order of the current code); `fig5_seasonal_heatmap.pdf` restored, since script 07 builds it from the current held-out seasonal results; `coef_comparison.csv` and `table4_seasonal_r2.tex`, which no current script writes, moved to `output/legacy/` (ignored)
- `00_setup.R` package comment lists the packages actually used

**Clean-room test:** the files tracked by git were copied into an empty folder with every output deleted, the Zenodo zip was unzipped into `data/` (32/32 checksums matched), and the ERA5-Land and cell-level files were linked in. Scripts 00b–11 ran without errors and without any `CH3_*` variable set, and the paper compiled from the regenerated outputs. 53 outputs were byte-identical, and the remaining 29 differed only in embedded dates, xtable comments, the validation run-time column, or row order. `bash run_all.sh` with only the Zenodo archive reproduced the same core outputs.

**Personal checklist:** `SUBMISSION_TODO.md` (ignored) lists the remaining steps before submission.

### 2026-10-27 — Replication package (GitHub + Zenodo)

**Data layout and paths:**
- New `data/` folder with a documented layout (`data/README.md`): `ba_inputs/`, `shapefiles/`, `population/`, `era5land/`, `cells/`; only the README is tracked by git. A Zenodo archive of `ba_inputs/` + `shapefiles/` + `population/` (38 files, 235 MB, with a sha256 manifest) was built in `../Chapter3_Publication_zenodo/`
- `00_setup.R` defines every input path (`DATA_DIR` → `data/`; `BA_INPUT_DIR`, `SHAPE_FILES`, `POP_FILE`, `ERA5LAND_DIR`, `COARSEN3X_DIR`, `COARSEN5X_DIR`, `CELL_FILES`), overridable with `CH3_DATA_DIR`, `CH3_ERA5LAND_DIR`, `CH3_COARSEN3X_DIR`, `CH3_COARSEN5X_DIR`, `CH3_CELL_DIR`; removed the unused `shp_15` / `r2_all` entries and the `CH3_ELEC_DIR` variable
- Removed the last hardcoded machine paths (`00b_ba_mapping.R`, `07b_ba_map.R`); scripts 10, 10b, 10c and 11 use the central paths. `07b` reads the lon/lat polygons (same geometry as the LCC originals; `ID` cast to integer) and projects them to the original Lambert Conformal Conic definition for display, so the maps are unchanged
- Script bootstrap: every script now locates `code/` whether `source()`d or run with `Rscript` from any working directory (the previous `sys.frame(1)` one-liner failed under `Rscript` with "not that many frames on the stack"); `00_setup.R` finds the project root the same way

**Preprocessing archive (`code/preprocessing/`):** 17 upstream R scripts (downloads and shapefiles, cleaned EIA-930 demand aggregation, weather-to-BA population weighting for NARR / ERA5-Land / MERRA2, demand-weather combination, optimal-spline training) archived unchanged, plus the two ERA5-Land Python scripts (data directory now taken from `CH3_ERA5LAND_DIR`); `code/preprocessing/README.md` documents the chain and its known gaps

**Repository hygiene:** `.gitignore` (data/, `all_data*.RDS`, `DW*_era5_*.RDS`, `output/intermediate/`, staging dir, LaTeX build files, `.DS_Store`, `IMPROVEMENT_PLAN.md`); README rewritten around the replication package (what is where, environment variables, input format, provenance)

**Paper:** the Data section and the new "Code and data availability" section state that the demand series is the screened and imputed EIA-930 release v1.1 of Ruggles et al. (2020, *Scientific Data*; new reference `ruggles20`) and point to the GitHub repository and the Zenodo archive (URL / DOI placeholders to fill in)

### 2026-10-26 — Fifth and Sixth Codex Review Responses (perturbation analysis)

**`code/11_perturbation_analysis.R` rebuilt:**
- ERA5-Land population weights are rebuilt on the monthly NetCDF template (aggregate ×32 → bilinear project → exact extract, as in 10c); the archived ERA5-Land popweight file indexed a different raster layout and mislocated cells
- BAs merged by verified ID (ERCOT shapefile ID 5723 → `sf_id` 1), no positional mapping; hard validation gate (31 BAs, full hour coverage, mean |err| ≤ 0.01 and max ≤ 0.10 degree-hours) that stops before any publication output is written; `perturbation_validation.csv` always written
- Two-stage design with the intermediate in `output/intermediate/`; `CH3_PERTURB_STAGE2_ONLY=1` reruns stage 2; stale outputs deleted at start-up and a staging directory promoted only after the gate passes
- Deltas applied to the aligned BA data; matched-hour denominators; local-month seasons; common peak hours (top 1% of observed demand per BA); regional totals from each window's own baseline predicted demand; leave-one-year-out refits and paired cross-product differences with standard errors (`perturbation_paired.csv`, `perturbation_stability.csv`, appendix `table_perturbation_stability.tex`)
- Figure 9 per-region ordering fixed (region-specific factor key); `:=` on a `readRDS` object inside a function fixed with `setalloccol()`

**Paper:** abstract, methods, results, discussion and conclusion rewritten around the regenerated numbers (+1°C summer spreads of 0.4 / 0.4 / 0.5 pp in East / West / ERCOT; ERA5-Land largest in the East and ERCOT, NARR in the West; stable across refits); no resolution-causal claim; NARR described as cubic-spline (not linearly) interpolated; appendix renamed "Additional Figures and Tables" and the stability table added; Figure 9 caption shortened; 38 pages, zero overfull boxes

**README:** script 11 section rewritten (method, required inputs, two stages, validation-gate values from the 2026-10-26 run, stale-output protection)

### 2026-10-23 — Fourth Codex Review Response

**Factual corrections (A items):**
- Removed false NARR-discontinuation claim (NARR is updated through Sept 2026). Replaced with dataset-agnostic recommendation
- Fixed Bloomfield et al. reference: corrected from *Advances in Applied Energy* (wrong DOI) to *BAMS* workshop report (DOI 10.1175/BAMS-D-20-0256.1) with correct author list
- Fixed Staffell-Pfenninger title: removed "in Europe" (study is about Britain)
- Fixed Mistry paraphrase: changed "ERA5" to "ERA5-Land" (correct product in that study)
- Fixed literature sentence: S&P is an "original modeling study" not a "review"; Bloomfield is a "workshop report"
- Corrected MWh interpretation: 0.0038 log points → ~85 MWh (was 0.004 → 89 MWh); reframed as "illustrative error scale" with caveat that log-RMSE difference is not directly an MWh forecast error reduction
- Fixed dot-whisker plot caption: now says "Eastern and Western Interconnects (30 BAs)" (ERCOT excluded in code)
- Qualified assimilation explanation: ERA5-Land does not directly assimilate observations, inherits via ERA5 atmospheric forcing; cannot attribute ranking to any single design factor
- Recast climate-projection paragraph as conditional ("potential implications", "could propagate") rather than asserting tested result; removed S&P citation from that claim; scoped to motivation

**Reproducibility (C items):**
- Regenerated `dm_bandwidth_sensitivity_detail.csv` (was missing; 90 rows, 30 BAs × 3 bandwidths)
- Added Benjamini-Hochberg correction to DM section: all 25 nominally significant directional results retained at 5% FDR
- Added BH computation to `code/04_diebold_mariano.R`, outputs `dm_bh_correction.csv`
- Fixed seasonal heatmap: excluded ERCOT (was showing "NA" facet label); updated caption
- Updated Taylor diagram caption: ERA5-Land is "a plotting reference, not observed truth"
- Included `table4_seasonal_rmse.tex` in appendix (three-way seasonal RMSE table)
- Fixed marginal weather contribution description: "adjusted-R² gap ratio" with displayed formula (was "share of unexplained variance")
- Added `09_additional_figures.R` to README run-order
- Noted bandwidth sensitivity covers East/West only
- Fixed CODE_DIR bootstrap in `04b_dm_bandwidth_sensitivity.R`
- Paper compiles cleanly at 33 pages, zero overfull hbox warnings


### 2026-10-21 — Visualizations, Applications, and Literature Expansion

**New figures (4 added):**
- `fig_dotwhisker_rmse.pdf`: Cleveland dot plot showing held-out RMSE for all 31 BAs by dataset (main text)
- `fig_seasonal_heatmap.pdf`: Heatmap of ERA5-NARR RMSE difference by BA × season with diverging colors (main text)
- `fig_spline_robustness.pdf`: Heatmap of ERA5-NARR R² difference across 25 spline df combinations (main text)
- `fig_taylor_diagram.pdf`: Taylor diagram comparing NARR and MERRA2 temperature against ERA5-land reference (appendix)
- Embedded 3 previously unused figures in appendix: `fig4_r2_climate_model.pdf`, `fig_temp_correlation.pdf`
- Created `code/09_additional_figures.R` for all new figures

**Application / "so what" improvements (paper.tex):**
- Added climate-projection paragraph: reanalysis-trained demand models feed into climate-impact projections, so dataset choice matters beyond the 2016–2018 window (cites Auffhammer & Aroonruengsawat 2011, Staffell & Pfenninger 2018)
- Added NARR discontinuation note: NARR production ended 2023, ERA5-land is the only viable option going forward
- Added ERA5-land assimilation advantage: IFS Cy41r2 assimilates more observational data than NARR/MERRA2 systems
- Translated RMSE to practical units: 0.004 log-point RMSE difference ≈ 89 MWh/BA/hour (0.4% of demand)
- Added practical recommendations paragraph at end of Discussion

**New references (3 added to references.bib):**
- Auffhammer & Aroonruengsawat (2011, *Climatic Change*) — climate-impact demand projections
- Staffell & Pfenninger (2018, *Energy*) — weather impact on electricity supply/demand in Europe
- Bloomfield et al. (2021, *Advances in Applied Energy*) — review of reanalysis in energy systems

**Literature framing (paper.tex Introduction):**
- Strengthened contribution paragraph: connected to Auffhammer et al. (2013) "not innocuous" point, cited recent energy-weather reviews

**Structural improvements:**
- Replaced hardcoded CV and DM summary tables with `\input{}` of generated .tex files (code-prose consistency)
- Added dataset characteristics table (Table 1) in Data section
- Moved climate model R² tables to appendix
- Added `code/06_summary_tables.R` generation of `table_cv_summary.tex` and `table_dm_summary_main.tex`
- Fixed dataset table overfull hbox by using `\small` font and abbreviated columns
- Paper compiles cleanly at 32 pages with zero warnings

### 2026-10-22 — Third Codex Review Response

**Citation and literature fixes:**
- Removed invalid Dang-Ngo et al. (2015) IAUC Newsletter reference (article not found in issue 56). Replaced with `\citep{msm22}` for the same point about station placement
- Fixed Tulger Kara compound surname in BibTeX (`{Tulger Kara}, G.` not `Kara, G. T.`)
- Fixed Mistry et al. author list: reduced from 65 individual consortium members to first 3 + "and others" with MCC network note, matching publisher byline style
- Nuanced Sheridan et al. paraphrase: now notes geographically varying agreement and that coarser ERA5 can match stations as well as finer ERA5-Land for extreme event identification
- Added Hong, Wang, and White (2015, *Int. J. Forecasting*) — weather station selection for load forecasting
- Added Ramirez Camargo and Schmidt (2020, *Sustainable Energy Technologies and Assessments*) — ERA5-Land vs MERRA-2 for PV simulation
- Sharpened contribution statement: now explicitly acknowledges prior outcome-based weather comparisons exist

**Interpretation fixes:**
- Removed temporal resolution attribution for NARR vs MERRA2 (products differ in many dimensions)
- Fixed "share of unexplained variance" to explicit formula: $(R^2_w - R^2_b) / (1 - R^2_b)$ using adjusted R²
- Added cold-regime BA denominators (12/15 East, 14/15 West) beside extreme temp results
- Labeled RMSE as "log-demand RMSE" and effect sizes as "averaged across BAs"
- Softened in-sample vs held-out R² gap interpretation (different metrics, not a clean generalization test)
- Scoped conclusion recommendation to "similar retrospective load-modeling applications"

**Reproducibility:**
- Created `code/04b_dm_bandwidth_sensitivity.R` with parameterized bandwidth, saving BA-level test stats and p-values
- Fixed CODE_DIR bootstrap: all 14 scripts now self-locate their directory before sourcing 00_setup.R
- Fixed `\cite` → `\citep` for parenthetical citations (line 54)

**PDF presentation:**
- Shortened abstract (~40% shorter) to fit on page 1
- Added `microtype` package — eliminated all overfull hbox warnings
- Updated README.md title ("Forecast" → "Modeling"), seasonal description (held-out RMSE, not R²/coefficients)
- Removed stale `fig5_seasonal_heatmap.pdf` (from old in-sample seasonal run)
- Fixed seasonal table precision in 06_summary_tables.R (`digits=4`), renamed label/file to `seasonal_rmse`

### 2026-10-21 — Bibliography, Citations, and Replication (Second Codex Review, cont.)

**Bibliography overhaul:**
- Created `references.bib` — managed BibTeX file replacing hand-written `\begin{thebibliography}`
- All 17 references now in .bib with DOIs where available
- Replaced Molod et al. (2015) GEOS-5 paper with Gelaro et al. (2017) — the canonical MERRA-2 product description (Journal of Climate, 30(14):5419–5454)
- Mistry et al. (2022) now includes full 65-author list (was truncated to 3)
- Converted all manual "Author et al.\ (Year)" citations to natbib `\citet{}` commands

**Replication improvements:**
- `code/00_setup.R`: Replaced hardcoded absolute paths with configurable paths. Project root auto-detected from script location or `CH3_ROOT` env var. Data directory configurable via `CH3_DATA_DIR` env var (falls back to author's local path)

### 2026-10-21 — Second Codex Review Response

**Code fixes:**
- `functions.R`: Rewrote `seasonal_r2()` to use leave-one-year-out held-out predictions instead of in-sample fitted values. Removed misleading `adj_r2` column; returns only `rmse` and `n_obs` per season
- `05_seasonal_analysis.R`: Rewrote to call updated held-out `seasonal_r2()`. Removed in-sample CDH/HDH coefficient comparison
- `06_summary_tables.R`: DM summary table now reports directional significance (Ds1_signif, Ds2_signif) instead of lumping all significant results. Seasonal table uses RMSE (not adj_r2)
- Re-ran 05_seasonal_analysis.R and 06_summary_tables.R with fixes

**DM bandwidth sensitivity analysis (new):**
- Computed DM tests at bandwidths 29, 72, and 168 hours for East and West ERA5 vs NARR
- East: 14/14/13 significant ERA5 wins — highly stable
- West: 8/8/8 significant ERA5 wins, 2/2/2 NARR wins — fully stable
- Saved results to `dm_bandwidth_sensitivity.csv`

**Paper.tex corrections (responding to second review Sections 1–5):**
- Section 1: Updated seasonal numbers from held-out analysis — East: Summer 14/15 (was 13), Winter 11/15; West: Fall only 7/15 (was 8). Changed seasonal interpretation to note Western fall is not a clear ERA5 win
- Section 2: Fixed Roberts et al. citation (iScience 25(9), 104940; correct authors: Roberts, Zhang, Yuan, Jones, Fripp). Fixed Kara and Elbir (2024) citation (correct journal: Dokuz Eylül Üniversitesi). Fixed Xu et al. (2022) citation (correct journal: J. Hydrology: Regional Studies). Added ERA5-Land citation (Muñoz-Sabater et al., 2021)
- Section 3: Added HAC bandwidth sensitivity paragraph reporting stability across bw=29/72/168. West ERA5 wins stable at 8 across all bandwidths. Fixed DM summary table column headers for directional clarity
- Section 4: Added practical effect sizes (East 5.7%, West 2.0%, ERCOT 13.6% RMSE reduction). Tempered "holds across all seasons" claim — now notes Western fall exception (7/15). Changed "forecasting is most challenging" to "modeling" for consistency with retrospective framing. Added BA-level distribution caveat for Western results
- Section 5: Filled email placeholder (address corrected 2026-10-29). Removed abstract `\clearpage` to fix page break. Added `\clearpage` before appendix figures to fix float ordering (tables were appearing after maps)

### 2026-10-19 — Major Revision (Codex Review Response)

**Code fixes:**
- `functions.R`: Fixed OOS R² from squared correlation (cor²) to proper predictive R² (1 - SSres/SStot). Previous metric inflated held-out scores and could change rankings.
- `08b_extreme_temp.R`: Rewrote to use ERA5 temperature as common reference for defining temperature regimes across ALL datasets (previously each dataset used its own temperature, creating different sample sizes — ERA5 had 10,709 hot hours vs NARR's 26,716 in East). Now uses held-out (leave-one-year-out) predictions instead of fitted residuals.
- `04_diebold_mariano.R`: Fixed misleading code comment ("positive = ERA5 better" → correctly "negative loss_diff = ERA5 better")
- `06_summary_tables.R`: Fixed East table caption from "East Interconnect and ERCOT" to "Eastern Interconnect" (table didn't include ERCOT)
- Re-ran 03_cross_validation.R and 08b_extreme_temp.R with fixes

**Paper.tex corrections (responding to reviewer items A1–D):**
- A1: Reframed spline specification — fixed df=5 is now explicitly the primary spec; BA-specific optimal splines are the sensitivity check (matching what the code actually does)
- A2: Updated CV table with proper predictive R² numbers (e.g., East weather: 0.911/0.900/0.885 vs old 0.917/0.907/0.895). Updated IS-OOS gap discussion (0.014–0.020, not 0.008–0.011)
- A3: Rewrote DM summary table to report wins in each direction separately (West ERA5 vs NARR: 8 signif ERA5 wins + 2 signif NARR wins, not "10/15 significant"). Fixed figure caption from "positive = ERA5 better" to "negative = ERA5 better"
- A4: Updated extreme temp section with held-out results and common reference. East: ERA5 advantage largest in cold (-0.008), not hot. West: largest in hot (-0.004)
- B1: Added trend term to both equations. Corrected CDH/HDH definition to grid-cell-level computation with population weighting (not threshold applied to BA-average temp). Added note that CDH and HDH can both be positive in the same hour
- B2: Reframed as "retrospective" comparison throughout. Title changed from "Forecasting" to "Modeling". Added explicit caveat that leave-one-year-out CV can train on future years. Removed operational forecasting implications
- B3: Softened spatial resolution claims throughout. Added caveat that products differ in assimilation, land-surface models, etc. Added suggestion for coarsening diagnostic. Noted terrain explanation is plausible but untested
- C: Narrowed novelty claim. Acknowledged prior outcome-based reanalysis comparisons exist
- D: Fixed spline robustness claim (20/25 positive, range -0.001 to +0.004, not "all 25" with range "0.002 to 0.005"). Fixed R² difference ranges (0.002–0.019, not 0.001–0.015). Fixed West climate model claim (ERA5 slightly ahead, not NARR). Fixed seasonal description (West: winter 12/15, not summer/fall emphasis). Added ERA5-Land citation (Muñoz-Sabater et al., 2021). Removed "sole metric in an earlier version" dissertation language

### 2026-10-15 — Pre-submission Polish
- Added explicit contribution paragraph at end of Introduction
- Added Burke, Hsiang & Miguel (2015, *Nature*) and Carleton & Hsiang (2016, *Science*) citations — canonical climate econometrics references
- Dell et al. (2012) now cited in text (was only in bibliography)
- Added JEL codes: Q41, Q54, C53
- Added sample size info: ~26,000 hourly observations per BA after alignment
- Added Data Availability statement with URLs for ERA5, NARR, MERRA2, EIA
- Referenced BA map (Figure A.1) from main text Data section
- Removed dissertation language ("An earlier version of this analysis...")
- Paper compiles cleanly at 22 pages

### 2026-10-15 — Embed Tables and Figures in paper.tex
- Added `\input` for 3 tables that were referenced but missing: `table_temp_summary.tex`, `table2_r2_east_weather.tex`, `table2_r2_west_weather.tex`
- Embedded 6 figures into the paper body:
  - `fig_temp_density.pdf` — temperature distributions (Section 3.2)
  - `fig2_r2_east_weather.pdf` — East IC R² by BA (Section 4.1)
  - `fig3_r2_west_weather.pdf` — West IC R² by BA (Section 4.1)
  - `fig7_dm_test.pdf` — DM test statistics (Section 4.3)
  - `fig_extreme_temp_rmse.pdf` — RMSE by temperature regime (Section 4.5)
- Embedded 2 figures in appendix:
  - `fig_ba_map_ids.pdf` — BA region map with sf_id labels
  - `fig_ba_map_best_dataset.pdf` — BA map colored by best-performing dataset
- All cross-references resolved; paper compiles cleanly at 21 pages

### 2026-10-04 — Initial Setup
- Created `Chapter3_Publication/` directory
- Created `IMPROVEMENT_PLAN.md` with detailed assessment and timeline
- Created this `CHANGELOG.md` to track all changes

### 2026-10-06 — Paper Draft (paper.tex)
- Created `paper.tex` — standalone journal article rewritten from Chapter 3

**Structural changes from dissertation:**
- Removed all chapter references ("Chapter 1", "Chapter 3")
- Added abstract with keywords
- Changed from "we" to "I" (solo-authored, though original had some "we" mixed in)
- Reorganized into standard journal structure: Intro → Methods → Data → Results → Discussion → Conclusion
- Split original "Data and Results" into separate Data and Results sections
- Added Appendix with BA mapping tables

**Content kept from original:**
- Introduction paragraphs on weather data in economics (lightly edited for flow)
- Literature review citations (Acevedo 2020, Mistry 2022, Sheridan 2020, Arshad 2021, Xu 2022, Kara 2024)
- Weather Model and Climate Model equations (Eq 1–2)
- CDH/HDH definitions
- Data descriptions for NARR, MERRA2, ERA5-land
- Population weighting methodology description
- West IC geographic discussion (mountains, plateaus, complex terrain)
- Core finding: ERA5 > NARR > MERRA2, consistent with spatial resolution
- Caveats: limited to US, limited to temperature, limited to this demand model

**New content added:**
- Methods section 2.2: Comparison metrics (OOS R², DM test, marginal weather contribution, RMSE)
- Section on sample alignment methodology
- Data section 3.2: Temperature comparison across datasets (correlations, bias)
- Results 4.2: Out-of-sample CV table for all 31 BAs (original only had BA1)
- Results 4.3: Diebold-Mariano test summary table
- Results 4.4: Sensitivity to spline specification (optimal vs fixed df=5)
- Results 4.5: Seasonal and extreme temperature analysis
- Expanded Discussion section with interpretation of West IC results
- BA identification tables in Appendix

**Writing style notes:**
- Kept original author's direct, concise writing style
- Avoided AI-style hedging and superlatives
- Did not add unnecessary qualifiers or overstate findings
- Preserved specific numerical results rather than vague claims

### 2026-10-05 — Final Methodology Improvements
- Updated `02_insample_r2.R` to use aligned data (`all_data_aligned.RDS`). Now ALL analysis scripts use consistent aligned samples.
- Created `08b_extreme_temp.R`: Extreme temperature analysis — RMSE by temperature regime (cold <0°C, mild 0-30°C, hot >30°C) and by quantile (bottom/top 5%). Key finding: ERA5's advantage is largest during extreme heat in West IC and extreme cold in East IC.
- Created `07b_ba_map.R`: BA map figures showing the 15 consolidated regions per interconnect, labeled with sf_id numbers. Second map colors BAs by best-performing dataset.
- Re-ran all tables and figures with fully consistent aligned data.

### 2026-10-05 — Publication Readiness Improvements
- Created `00b_ba_mapping.R`: Maps sf_id (1-15) to constituent utility names for both interconnects. Uses two-step lookup through aggregation IDs and EIA crosswalk. Generates LaTeX tables and CSV.
- Created `01c_temp_comparison.R`: Direct temperature comparison across datasets — summary stats, pairwise correlations (East: ERA5-NARR 0.984, ERA5-MERRA2 0.993; West: 0.984, 0.987), bias statistics (ERA5 ~0.7°C cooler than NARR in East), CDH/HDH correlations, density plots, scatter plots, and correlation heatmaps.
- Updated `03_cross_validation.R`, `04_diebold_mariano.R`, `05_seasonal_analysis.R`, `08_robustness.R` to use aligned data (`all_data_aligned.RDS`) instead of unaligned data, ensuring consistent sample sizes across all analyses.
- Re-ran all analysis scripts (02-08) with aligned data. Key results confirmed: ERA5 > NARR > MERRA2 in both in-sample and out-of-sample (OOS) metrics. DM tests: ERA5 significantly better than NARR in 14/15 East BAs, 10/15 West BAs. ERA5 significantly better than MERRA2 in all 30 BAs.

### 2026-10-04 — Methodology Improvements
- Created `01b_align_samples.R`: Aligns samples across all 3 datasets by restricting to the intersection of hours present in all datasets. Confirmed baseline R² is now exactly identical (0.66126760 for BA1 East across all 3 datasets).
- Created `02b_optimal_splines_comparison.R`: Re-runs the full comparison using published BA-specific optimal splines from Roberts et al. (2022) instead of fixed df=5. Adds "% of unexplained variance closed" metric and RMSE reduction analysis.
- Fixed `06_summary_tables.R`: Resolved `rbind` error caused by mismatched column names in DM test summary table.
- All 10 original scripts (00-08 + functions.R) verified to run successfully with correct data access.

### 2026-10-04 — Analysis Code Created
- Created `code/` directory with 10 R scripts (numbered 00-08 + functions.R)
- Created `output/tables/` and `output/figures/` directories
- Created `README.md` with full documentation of scripts and running order

**New analyses added (not in original Chapter 3):**
- `03_cross_validation.R`: Out-of-sample CV R² for ALL 31 BAs (original only did BA1)
- `04_diebold_mariano.R`: Statistical significance tests for forecast differences
- `05_seasonal_analysis.R`: Winter/Spring/Summer/Fall performance decomposition
- `08_robustness.R`: Spline DF sensitivity, peak/off-peak hours, RMSE ranking consistency

**Replicated and improved:**
- `02_insample_r2.R`: Replicates original analysis with cleaner code and ERCOT included
- `06_summary_tables.R`: LaTeX-formatted tables (original only had figures)
- `07_publication_figures.R`: Publication-quality figures with consistent styling

**Infrastructure:**
- `00_setup.R`: Centralized path config (original had hardcoded Windows paths)
- `01_load_data.R`: Unified data loading with validation checks
- `functions.R`: Shared utilities (DM test, CV, seasonal R², etc.)

---

*Format: Each entry should include the date, a brief description of the change, the file(s) modified, and the rationale.*
