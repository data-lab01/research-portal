#!/bin/bash
#SBATCH --job-name=r-analysis
#SBATCH --partition=batch
#SBATCH --cpus-per-task=2
#SBATCH --mem=4G
#SBATCH --time=02:00:00
#SBATCH --output=%x-%j.out
##SBATCH --account=myproject

Rscript analysis.R
