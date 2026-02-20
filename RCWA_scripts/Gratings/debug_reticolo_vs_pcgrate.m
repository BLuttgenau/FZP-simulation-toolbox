%% Simple diagnostic for blazed grating efficiency issue
%% Add this to your existing code for debugging

%% Quick diagnostic checks
fprintf('\n=== QUICK DIAGNOSTIC ===\n');

% 1. Check if design wavelength is in your calculation range
lambda0_m = 1239/640*1e-9;
Es_eV = linspace(350,600,10); % Just 10 points for quick check
lambdas_m = 1.2398e-06./Es_eV;

fprintf('Design wavelength: %.3f nm (%.0f eV)\n', lambda0_m*1e9, 1.2398e-6/lambda0_m);
fprintf('Your calculation range: %.3f - %.3f nm (%.0f - %.0f eV)\n', ...
    max(lambdas_m)*1e9, min(lambdas_m)*1e9, min(Es_eV), max(Es_eV));

% 2. Test one calculation manually
pitch_m = 1/4444.44e3;
blaze_angle_rad = 2.9 * pi/180;
antiblaze_angle_rad = 20 * pi/180;
grazing_angle_rad = (90-82) * pi/180;  % 8 degrees grazing
test_lambda = 2e-9;  % 2 nm wavelength
material = 'Au';

fprintf('\nTest parameters:\n');
fprintf('  Pitch: %.3f μm\n', pitch_m*1e6);
fprintf('  Blaze angle: %.1f° (%.4f rad)\n', 2.9, blaze_angle_rad);
fprintf('  Anti-blaze angle: %.1f° (%.4f rad)\n', 20, antiblaze_angle_rad);
fprintf('  Grazing angle: %.1f° (%.4f rad)\n', 8, grazing_angle_rad);
fprintf('  Test wavelength: %.1f nm\n', test_lambda*1e9);

% 3. Try the calculation with error handling
try
    eta_test = Blazr.efficiency_asymmetric_blazed(pitch_m, ...
        blaze_angle_rad, antiblaze_angle_rad, test_lambda, grazing_angle_rad, material);
    fprintf('  Result: %.6f\n', eta_test);
    
    if eta_test == 0
        fprintf('  WARNING: Zero efficiency - check parameters or function\n');
    elseif eta_test < 0.001
        fprintf('  WARNING: Very low efficiency - possible parameter issue\n');
    else
        fprintf('  Efficiency looks reasonable\n');
    end
    
catch ME
    fprintf('  ERROR: %s\n', ME.message);
    fprintf('  Check if Blazr toolbox is properly installed and in path\n');
end

% 4. Check angle conversion
fprintf('\nAngle conversions:\n');
fprintf('  82° from normal = %.1f° grazing incidence\n', 90-82);
fprintf('  This should be correct for your 8° grazing setup\n');

% 5. Suggest modified wavelength range
design_energy_eV = 1.2398e-6/lambda0_m;
fprintf('\nSuggested fixes:\n');
fprintf('1. Change your energy range to include design wavelength:\n');
fprintf('   Es_eV = linspace(%.0f, %.0f, 240);\n', design_energy_eV-100, design_energy_eV+100);
fprintf('2. Double-check Blazr function documentation for parameter order\n');
fprintf('3. Verify material string format (try ''Gold'' if ''Au'' fails)\n');

%% Test the Blazr function with debugging
% Add this to your main code to debug the issue

%% Test 1: Use the debug version to see what's happening
pitch_m = 1/4444.44e3;
blaze_angle_rad = 2.9 * pi/180;
antiblaze_angle_rad = 20 * pi/180;
grazing_angle_rad = 8 * pi/180;
test_wavelength = 2e-9; % 2 nm
material = 'Au';

fprintf('=== TESTING BLAZR FUNCTION ===\n');

% Test with debug version if available
try
    [eta_debug, debug_info] = Blazr.efficiency_asymmetric_blazed_debug(pitch_m, ...
        blaze_angle_rad, antiblaze_angle_rad, test_wavelength, grazing_angle_rad, material);
    fprintf('Debug efficiency: %.6f\n', eta_debug);
catch
    fprintf('Debug version not working, trying regular version...\n');
end

% Test regular version
try
    eta_regular = Blazr.efficiency_asymmetric_blazed(pitch_m, ...
        blaze_angle_rad, antiblaze_angle_rad, test_wavelength, grazing_angle_rad, material);
    fprintf('Regular efficiency: %.6f\n', eta_regular);
catch ME
    fprintf('Regular version failed: %s\n', ME.message);
end

%% Test 2: Try the simpler blazed function as comparison
fprintf('\n=== COMPARISON WITH SIMPLE BLAZED ===\n');

% Calculate effective thickness from your asymmetric angles
% For asymmetric grating, we can estimate effective thickness
slope_blaze = tan(blaze_angle_rad);
slope_antiblaze = tan(antiblaze_angle_rad);
x_peak = (pitch_m/2 * (slope_antiblaze + slope_blaze)) / (slope_blaze + slope_antiblaze);
h_max = slope_blaze * (x_peak + pitch_m/2);

fprintf('Estimated groove height: %.2f nm\n', h_max*1e9);

try
    eta_simple = Blazr.efficiency_blazed(pitch_m, h_max, test_wavelength, grazing_angle_rad, material);
    fprintf('Simple blazed efficiency: %.6f\n', eta_simple);
    
    if eta_simple > 0.001
        fprintf('SUCCESS: Simple method works - the issue is in asymmetric implementation\n');
    end
catch ME
    fprintf('Simple blazed failed: %s\n', ME.message);
end

%% Test 3: Try different wavelengths to find where efficiency peaks
fprintf('\n=== WAVELENGTH SWEEP TEST ===\n');
test_wavelengths = [1.5e-9, 2e-9, 2.5e-9, 3e-9]; % Different wavelengths

for wl = test_wavelengths
    try
        eta = Blazr.efficiency_asymmetric_blazed(pitch_m, ...
            blaze_angle_rad, antiblaze_angle_rad, wl, grazing_angle_rad, material);
        fprintf('λ = %.1f nm: η = %.6f\n', wl*1e9, eta);
    catch
        fprintf('λ = %.1f nm: FAILED\n', wl*1e9);
    end
end

%% Test 4: Check if material data exists
fprintf('\n=== MATERIAL DATA CHECK ===\n');
try
    load('data/n_au.mat','E_eV','n_c');
    test_energy = 1239/(test_wavelength*1e9); % Convert to eV
    n_mat = conj(interp1(E_eV, n_c, test_energy));
    fprintf('Material index at %.1f eV: %.4f + %.4fi\n', test_energy, real(n_mat), imag(n_mat));
    
    if isnan(n_mat)
        fprintf('ERROR: Material data interpolation failed!\n');
        fprintf('Available energy range: %.1f - %.1f eV\n', min(E_eV), max(E_eV));
        fprintf('Your test energy: %.1f eV\n', test_energy);
    end
catch ME
    fprintf('Material data loading failed: %s\n', ME.message);
    fprintf('Check if data/n_au.mat exists in your path\n');
end

%% Suggested fixes
fprintf('\n=== SUGGESTED FIXES ===\n');
fprintf('1. If simple blazed works but asymmetric doesn''t:\n');
fprintf('   - Use Blazr.efficiency_blazed with effective height\n');
fprintf('   - The asymmetric function may have geometric issues\n\n');

fprintf('2. If material data is missing:\n');
fprintf('   - Check if data/n_au.mat exists\n');
fprintf('   - Verify RETICOLO installation\n\n');

fprintf('3. If all methods fail:\n');
fprintf('   - Check RETICOLO V7 installation and path\n');
fprintf('   - Verify retio function works\n\n');

fprintf('4. For your specific case, try:\n');
fprintf('   - Extending wavelength range to include design point\n');
fprintf('   - Using symmetric blaze angles as test\n');