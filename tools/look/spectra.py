"""Sunlight, ozone and the eye, as numbers: what haze.py needs from outside.

SUN and OZONE are third-party tables, copied from Eric Bruneton's
"precomputed_atmospheric_scattering", atmosphere/demo/demo.cc, copyright
(c) 2017 Eric Bruneton, under the 3-clause BSD licence in LICENCE.bruneton.txt
beside this file. He made them from public measurements: the sun from "Reference
Solar Spectral Irradiance: ASTM G-173", extraterrestrial column (NREL), ozone
from the University of Bremen's molecular spectroscopy data for 233 K.

The eye's response is worked out, not looked up: the sums of bell curves of
Wyman, Sloan and Shirley, "Simple Analytic Approximations to the CIE XYZ Color
Matching Functions", Journal of Computer Graphics Techniques 2 (2), 2013,
table 1, for the CIE 1931 observer.
"""
import numpy as np

# Bins of 10 nm from 360 nm; what is quoted below is for their middles.
BIN_NM = 10.0
LAMBDA = 360.0 + BIN_NM * np.arange(48) + 0.5 * BIN_NM

# W m^-2 nm^-1 above the air, square to the sun.
SUN = np.array([
    1.11776, 1.14259, 1.01249, 1.14716, 1.72765, 1.73054, 1.6887, 1.61253,
    1.91198, 2.03474, 2.02042, 2.02212, 1.93377, 1.95809, 1.91686, 1.8298,
    1.8685, 1.8931, 1.85149, 1.8504, 1.8341, 1.8345, 1.8147, 1.78158, 1.7533,
    1.6965, 1.68194, 1.64654, 1.6048, 1.52143, 1.55622, 1.5113, 1.474, 1.4482,
    1.41018, 1.36775, 1.34188, 1.31429, 1.28303, 1.26758, 1.2367, 1.2082,
    1.18737, 1.14683, 1.12362, 1.1058, 1.07124, 1.04992,
])
# m^2 for each molecule.
OZONE = np.array([
    1.18e-27, 2.182e-28, 2.818e-28, 6.636e-28, 1.527e-27, 2.763e-27, 5.52e-27,
    8.451e-27, 1.582e-26, 2.316e-26, 3.669e-26, 4.924e-26, 7.752e-26, 9.016e-26,
    1.48e-25, 1.602e-25, 2.139e-25, 2.755e-25, 3.091e-25, 3.5e-25, 4.266e-25,
    4.672e-25, 4.398e-25, 4.701e-25, 5.019e-25, 4.305e-25, 3.74e-25, 3.215e-25,
    2.662e-25, 2.238e-25, 1.852e-25, 1.473e-25, 1.209e-25, 9.423e-26, 7.455e-26,
    6.566e-26, 5.105e-26, 4.15e-26, 4.228e-26, 3.237e-26, 2.451e-26, 2.801e-26,
    2.534e-26, 1.624e-26, 1.465e-26, 2.078e-26, 1.383e-26, 7.105e-27,
])
# Molecules m^-2 in a column of one Dobson unit, and the units in the sky.
DOBSON = 2.687e20
OZONE_COLUMN = 300.0
# Optical depth of the clear air, straight up: at 1 um for each metre, and the
# height of the air if it were as thick as at the ground all the way up.
RAYLEIGH_AT_1_UM = 1.24062e-6
AIR_HEIGHT_M = 8000.0

LUMENS_PER_WATT = 683.0
XYZ_TO_RGB = np.array([
    [3.2404542, -1.5371385, -0.4985314],
    [-0.9692660, 1.8760108, 0.0415560],
    [0.0556434, -0.2040259, 1.0572252],
])
LUMA = np.array([0.2126, 0.7152, 0.0722])


def rayleigh(nm):
    """Optical depth of the clear air, straight up."""
    return RAYLEIGH_AT_1_UM * (nm / 1000.0) ** -4 * AIR_HEIGHT_M


def ozone():
    """Optical depth of the ozone at LAMBDA, straight up."""
    return OZONE * OZONE_COLUMN * DOBSON


def _bell(nm, peak, below, above):
    width = np.where(nm < peak, below, above)
    return np.exp(-0.5 * ((nm - peak) / width) ** 2)


def observer(nm):
    """x, y and z of the CIE 1931 observer."""
    return np.array([
        1.056 * _bell(nm, 599.8, 37.9, 31.0) + 0.362 * _bell(nm, 442.0, 16.0, 26.7)
        - 0.065 * _bell(nm, 501.1, 20.4, 26.2),
        0.821 * _bell(nm, 568.8, 46.9, 40.5) + 0.286 * _bell(nm, 530.9, 16.3, 31.1),
        1.217 * _bell(nm, 437.0, 11.8, 36.0) + 0.681 * _bell(nm, 459.0, 26.0, 13.8),
    ])


def light(spectrum):
    """Linear RGB (sRGB primaries), in lux or cd/m2, of what is given at LAMBDA
    in W m^-2 nm^-1, for each steradian or not."""
    xyz = LUMENS_PER_WATT * BIN_NM * (observer(LAMBDA) @ spectrum)
    return XYZ_TO_RGB @ xyz


def luminance(rgb):
    return rgb @ LUMA


def to_srgb(linear):
    linear = np.maximum(linear, 0.0)
    return np.where(linear <= 0.0031308, 12.92 * linear, 1.055 * linear ** (1.0 / 2.4) - 0.055)
