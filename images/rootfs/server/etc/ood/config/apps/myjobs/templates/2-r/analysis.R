# Example: a linear model. Replace with your own work.
set.seed(1)
d <- data.frame(fertiliser_kg = runif(200, 0, 100))
d$yield_t <- 1.2 + 0.03 * d$fertiliser_kg + rnorm(200, sd = 0.4)
fit <- lm(yield_t ~ fertiliser_kg, data = d)
print(summary(fit))
cat("Cores available:", Sys.getenv("SLURM_CPUS_PER_TASK"), "\n")
