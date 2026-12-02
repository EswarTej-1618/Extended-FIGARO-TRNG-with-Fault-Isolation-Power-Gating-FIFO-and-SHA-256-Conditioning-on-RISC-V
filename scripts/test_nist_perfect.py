import os
import subprocess

filename = "urandom_5mb.bin"
with open(filename, "wb") as f:
    f.write(os.urandom(5 * 1024 * 1024))

print("Created 5MB of os.urandom. Running NIST SP 800-90B...")
cmd = f"wsl ./SP800-90B_EntropyAssessment/cpp/ea_non_iid -i -a -v {filename} 8"
result = subprocess.run(cmd, shell=True, capture_output=True, text=True)
print(result.stdout)
