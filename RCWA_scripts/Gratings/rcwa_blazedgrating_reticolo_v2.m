%% Modified Grating Parameters for Your Specifications

% Your grating parameters
g = 2847.22e3;          % 2487 lines/mm 
pitch_m = 1/g;       % Grating period in meters
theta_blaze_deg = 2.9;  % Blaze angle in degrees
theta_blaze_rad = theta_blaze_deg * pi/180;
thickness_m = pitch_m * tan(theta_blaze_rad);  % Height of blazed profile

% Energy range
Es_eV = linspace(120, 1200, 201);  % 200-600 eV with 201 points
lambdas_m = 1.2398e-06 ./ Es_eV;  % Convert eV to wavelength in meters

% Incidence angle (8 degrees grazing = 82 degrees from normal)
grazing_angle_deg = 8;  % Grazing angle to surface
alpha_deg = 90 - grazing_angle_deg;  % Convert to angle from normal
alpha_rad = alpha_deg * pi/180;

% Material
material = 'Au';  % or change to your coating material
m = 1;  % First diffraction order

%% Calculate Efficiency at Fixed Incidence Angle

etas = zeros(1, length(lambdas_m));

fprintf('Calculating diffraction efficiency...\n')
for i_l = 1:length(lambdas_m)
    fprintf('Calculating wavelength %i/%i\r', i_l, length(lambdas_m))
    
    % Calculate efficiency using Blazr.efficiency_blazed function
    % Note: The function takes angle from normal (pi/2 - alpha_rad gives grazing angle)
    etas(i_l) = Blazr.efficiency_blazed(pitch_m, thickness_m, ...
        lambdas_m(i_l), pi/2 - alpha_rad, material);
end
fprintf('\nCalculation complete!\n')

%% Plot Results
figure;
plot(Es_eV, etas, '.-b', 'LineWidth', 1.5)
xlabel('Photon Energy [eV]')
ylabel('Diffraction Efficiency')
title(sprintf('Grating Efficiency: %d lines/mm, %1.1f° blaze, %1.1f° grazing', ...
    g/1e3, theta_blaze_deg, grazing_angle_deg))
grid on
xlim([150 1200])
ylim([0 max(etas)*1.1])

%% Calculate diffracted angle for each energy (optional)
betas_rad = zeros(1, length(lambdas_m));
for i_l = 1:length(lambdas_m)
    % Grating equation: sin(alpha) + sin(beta) = m * g * lambda
    sin_beta = m * g * lambdas_m(i_l) - sin(alpha_rad);
    if abs(sin_beta) <= 1
        betas_rad(i_l) = asin(sin_beta);
    else
        betas_rad(i_l) = NaN;  % No diffraction at this energy
    end
end

% Plot diffracted angles
figure;
plot(Es_eV, abs(betas_rad)*180/pi, 'r-', 'LineWidth', 1.5)
xlabel('Photon Energy [eV]')
ylabel('Diffracted Angle [degrees from normal]')
title('Diffracted Angle vs Energy')
grid on

%% Check Au optical constants from n_au.mat
if exist('data/n_au.mat', 'file')
    data_au = load('data/n_au.mat');
    fprintf('Loaded n_au.mat successfully\n');
    fprintf('Variables: E_eV (size: %s), n_c (size: %s)\n', ...
        num2str(size(data_au.E_eV)), num2str(size(data_au.n_c)));
    
    % Display some sample values
    test_energies = [200, 500, 800];
    fprintf('\nAu optical constants at selected energies:\n');
    for E = test_energies
        [~, idx] = min(abs(data_au.E_eV - E));
        fprintf('E = %d eV: n = %.4f + %.4fi (closest E = %.1f eV)\n', ...
            E, real(data_au.n_c(idx)), imag(data_au.n_c(idx)), data_au.E_eV(idx));
    end
    
    % Check data range
    fprintf('\nEnergy range in file: %.1f - %.1f eV\n', ...
        min(data_au.E_eV), max(data_au.E_eV));
    
    % Interpolate Au data to your energy grid
    n_Au_interpolated = interp1(data_au.E_eV, data_au.n_c, Es_eV, 'pchip', 'extrap');
    
    % Plot the optical constants
    figure;
    subplot(2,1,1)
    plot(Es_eV, real(n_Au_interpolated), 'b-', 'LineWidth', 1.5)
    xlabel('Energy [eV]')
    ylabel('n (real part)')
    title('Au Optical Constants - Real Part')
    grid on
    
    subplot(2,1,2)
    plot(Es_eV, imag(n_Au_interpolated), 'r-', 'LineWidth', 1.5)
    xlabel('Energy [eV]')
    ylabel('k (imaginary part)')
    title('Au Optical Constants - Imaginary Part (absorption)')
    grid on
else
    error('n_au.mat file not found!');
end