# FPGA 2D Convolution Hardware Accelerator

A high-performance hardware accelerator for 2D Image Convolution implemented on Xilinx/AMD Zynq SoC FPGAs using **Vitis HLS**, **Vivado IP Integration**, and **PYNQ Python framework**. This project offloads compute-intensive 2D convolution tasks from the ARM processing system to custom programmable logic (PL), achieving dramatic speedups for real-time image processing operations.

---

## 🚀 Key Features

* **Hardware-Software Co-Design:** Uses a heterogeneous architecture comprising a Processing System (PS) running Linux on an ARM core and Programmable Logic (PL) executing a custom HLS IP core.
* **High-Level Synthesis (HLS) Optimization:** Explores multiple architectures including baseline, pipelining ($II = 1$), circular line buffers, and dataflow streams to maximize hardware throughput and resource efficiency.
* **AXI-Stream & AXI DMA Integration:** Implements robust high-speed streaming interfaces for continuous pixel feeding and low-latency result retrieval.
* **Python/PYNQ Runtime Integration:** Interacts with the hardware overlay via Jupyter Notebooks / Python scripts for rapid prototyping, DMA control, and exact verification against software references.
* **Supported Kernels:** Pre-configured and tested for standard image processing operations:
  * **Sobel X & Sobel Y** (Edge Detection)
  * **Gaussian Blur** (Smoothing/Noise Reduction)

---

## 🛠️ System Architecture & Workflow

```text
+-------------------------------------------------------+
|                 Processing System (PS)                |
|  - ARM Cortex-A9 / Linux OS                           |
|  - Python / PYNQ / Jupyter Notebook Control Interface |
+---------------------------+---------------------------+
                            | AXI-Lite / AXI DMA
+---------------------------v---------------------------+
|               Programmable Logic (PL)                 |
|  +------------------+     +------------------------+  |
|  |     AXI DMA      | --> | Custom 2D Conv HLS IP  |  |
|  |  (Data Mover)    | <-- | (Line Buffer + Stream) |  |
|  +------------------+     +------------------------+  |
+-------------------------------------------------------+
```

1. **Software Reference:** Computes the golden convolution reference in Python/C++ to verify numerical correctness.
2. **Data Packing & Transfer:** Image data is packed into 32-bit stream words on the PS side and transferred through AXI DMA.
3. **Hardware Acceleration:** The HLS core leverages internal line buffers and sliding windows to process pixels on-the-fly with pipelined execution.
4. **Benchmarking & Validation:** Results are unpacked, compared element-by-element with software baselines, and benchmarked for latency, speedup, and resource consumption.

---

## 📂 Repository Structure

```text
├── source/                  # HLS C++ source files & headers
│   ├── conv_baseline.cpp
│   ├── conv_pipeline.cpp
│   ├── conv_linebuffer.cpp
│   ├── conv_dataflow.cpp
│   ├── conv_dataflow_stream.cpp
│   └── conv_kernels.h
├── testbench/               # C++ testbench for simulation & verification
│   └── conv_kernels_tb.cpp
├── notebooks/               # PYNQ Jupyter notebooks for hardware execution
├── bitstream/               # Generated .bit and .hwh hardware handoff files
├── results/                 # Benchmark outputs, CSV logs, and generated plots
└── README.md
```

---

## ⚙️ Getting Started

### Prerequisites
* **Xilinx Vivado & Vitis HLS** (2020.x or newer recommended)
* **PYNQ-Z2 Board** (or compatible Zynq-7000 / Zynq UltraScale+ development boards)
* **Python 3.x** with `numpy`, `matplotlib`, and `pynq` libraries installed.

### 1. HLS Design Space Exploration
1. Open **Vitis HLS** and create a new project targeting your FPGA device (e.g., `xc7z020clg400-1` for PYNQ-Z2).
2. Add source files from `source/` and the testbench from `testbench/`.
3. Run **C Simulation** to verify algorithm correctness.
4. Run **C Synthesis** on the desired top function (`conv_dataflow_stream`) to generate performance and resource reports.

### 2. Vivado IP Integration
1. Export the HLS IP and import it into a new **Vivado Block Design**.
2. Connect the IP to the **Zynq Processing System** via **AXI Interconnect** and add an **AXI DMA** controller for stream data transfers.
3. Generate the Bitstream (`.bit`) and export the hardware handoff file (`.hwh`).

### 3. Execution & Benchmarking via PYNQ
1. Transfer the `.bit` and `.hwh` files along with the Jupyter notebook to your target board running PYNQ.
2. Run the notebook cells to:
   * Load the hardware overlay.
   * Configure the convolution IP registers via AXI-Lite.
   * Stream images through DMA and retrieve filtered outputs.
   * Evaluate performance metrics and speedup ratios against software execution.

---

## 📊 Performance Highlights
* **Throughput:** Pipelined architecture achieves an initiation interval ($II = 1$), processing pixels continuously clock-by-clock.
* **Speedup:** Hardware acceleration scales efficiently with image size, yielding substantial performance gains over general-purpose CPU baselines for high-resolution images.
