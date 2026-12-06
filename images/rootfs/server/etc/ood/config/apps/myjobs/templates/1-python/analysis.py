# Example: summary statistics of a CSV file. Replace with your own work.
import os
import numpy as np
import pandas as pd

threads = int(os.environ.get("SLURM_CPUS_PER_TASK", "1"))   # use this many threads, not more
rng = np.random.default_rng(1)
df = pd.DataFrame({"district": rng.choice(["Mpigi", "Masaka", "Gulu", "Mbale"], 1000),
                   "rainfall_mm": rng.gamma(4, 30, 1000)})
print(df.groupby("district")["rainfall_mm"].describe().round(1))
df.to_csv("rainfall.csv", index=False)          # files written here appear in the job folder
print(f"Done with {threads} core(s).")
