#!/usr/bin/env bash
# run_all.sh — run the analysis scripts in dependency order.
#
#   bash run_all.sh        core analysis, scripts 00b–09 and 12: every table and figure except the
#                          coarsening and perturbation results; needs only the Zenodo archive in data/
#   bash run_all.sh all    also the coarsening (10c, 10, 10b) and perturbation (11, 11b) analyses,
#                          which additionally need data/era5land/ and data/cells/ (see data/README.md)
#
# Each script's console output is written to logs/<script>.log; the run stops at the first failure.
# Paths can be overridden with the CH3_* environment variables documented in README.md.

set -u
cd "$(dirname "$0")" || exit 1

CORE="00b_ba_mapping 01_load_data 01b_align_samples 01c_temp_comparison 02_insample_r2
      02b_optimal_splines_comparison 03_cross_validation 04_diebold_mariano
      04b_dm_bandwidth_sensitivity 05_seasonal_analysis 08_robustness 08b_extreme_temp
      06_summary_tables 07_publication_figures 07b_ba_map 09_additional_figures 12_later_period"
EXTRA="10c_native_control 10_coarsening_experiment 10b_coarsen_merra2_res 11_perturbation_analysis
       11b_perturbation_gw"

case "${1:-core}" in
  core) SCRIPTS=$CORE ;;
  all)  SCRIPTS="$CORE $EXTRA" ;;
  *)    echo "usage: bash run_all.sh [core|all]" >&2; exit 2 ;;
esac

mkdir -p logs
if ! Rscript code/00_setup.R > logs/00_setup.log 2>&1; then
  echo "00_setup.R failed; see logs/00_setup.log" >&2; exit 1
fi
if grep -q "\[MISSING\]" logs/00_setup.log; then
  echo "Missing BA-level inputs (unzip the Zenodo archive into data/):" >&2
  grep "\[MISSING\]" logs/00_setup.log >&2; exit 1
fi

for s in $SCRIPTS; do
  start=$(date +%s)
  printf "%-34s " "$s"
  if Rscript "code/$s.R" > "logs/$s.log" 2>&1; then
    printf "ok %5ds\n" $(( $(date +%s) - start ))
  else
    printf "FAILED; see logs/%s.log\n" "$s"; exit 1
  fi
done
echo "Done. Rebuild the paper with: pdflatex paper; bibtex paper; pdflatex paper; pdflatex paper"
