FROM octave:latest

WORKDIR /home/octave/spectrum-sensing

# Install system dependencies
RUN apt-get update && apt-get install -y \
    git \
    && rm -rf /var/lib/apt/lists/*

# Copy project files
COPY . /home/octave/spectrum-sensing/

# Add project folder to Octave path by default
RUN echo "addpath(genpath('/home/octave/spectrum-sensing'));" >> /etc/octave.conf

# Default command: run smoke test
CMD ["octave", "--no-gui", "--quiet", "--eval", "smoke_test"]
