%% Line Grating RCWA Analysis using Reticolo - Transmission Mode with Customizable Plots
clear; close all; clc;
addpath(genpath('c:\Users\BLuttgenau\Documents\MATLAB\RETICOLO\Blazed_grating_COSMIC\RETICOLO V10\reticolo_allege_v10'));  % Windows
savepath(genpath('c:\Users\BLuttgenau\Documents\MATLAB\RETICOLO\Blazed_grating_COSMIC\RETICOLO V10\reticolo_allege_v10'));  % Windows


%% =================== USER-DEFINED PARAMETERS ===================
% Primary analysis parameters
DIFFRACTION_ORDER = 0;  % Main order to analyze
APPLY_ANGULAR_NORMALIZATION = false;  % Set to false to disable cos(β)/cos(α) normalization

% Define multiple thicknesses to analyze [nm]
THICKNESSES_NM = [15, 20, 25, 30];  % Modify this array as needed

% Polarization: 0 = TE (s-pol), 1 = TM (p-pol), 0.5 = unpolarized
POLARIZATION = 0.5;  % Unpolarized light

% RCWA convergence parameters
N_ORDERS_EXTRA = 8;  % Extra orders beyond minimum for convergence

%% =================== PLOT CONTROL PARAMETERS ===================
% Control what appears in each plot individually

% Figure 1: Main Results Controls
PLOT_CONFIG.Fig1.Enable = true;                          % Enable/disable entire figure
PLOT_CONFIG.Fig1.EnergyRange = [100, 1000];             % [min, max] eV for subplot 1
PLOT_CONFIG.Fig1.ThicknessesToPlot = [5, 15, 30];      % Which thicknesses to show in subplot 1
PLOT_CONFIG.Fig1.ShowEfficiencyMap = true;              % Show 2D efficiency map
PLOT_CONFIG.Fig1.ColorMapRange = [0, 100];              % Color scale limits for efficiency map [%]
PLOT_CONFIG.Fig1.ShowPeakAnalysis = true;               % Show peak efficiency plots

% Figure 2: Angular Analysis Controls  
PLOT_CONFIG.Fig2.Enable = true;                          % Enable/disable entire figure
PLOT_CONFIG.Fig2.AngleRange = [0, 25];                  % [min, max] degrees
PLOT_CONFIG.Fig2.AngleStep = 1;                         % Angle resolution in degrees
PLOT_CONFIG.Fig2.TestEnergies = [200, 400, 600, 1000];   % Energies to plot vs angle [eV]
PLOT_CONFIG.Fig2.ThicknessForAngular = 15;              % Thickness to use for angular analysis [nm]
PLOT_CONFIG.Fig2.ShowAngularMap = true;                 % Show 2D angular map

% Figure 3: Multi-Order Comparison Controls
PLOT_CONFIG.Fig3.Enable = true;                          % Enable/disable entire figure
PLOT_CONFIG.Fig3.Orders = [0, 1, 2, 3];                 % Which orders to compare
PLOT_CONFIG.Fig3.ThicknessForOrders = 20;               % Thickness for order comparison [nm]
PLOT_CONFIG.Fig3.EnergyRange = [100, 1000];             % Energy range for order comparison [eV]
PLOT_CONFIG.Fig3.ShowTransmissionAngles = true;         % Show transmission angle plot
PLOT_CONFIG.Fig3.ShowEnergyConservation = true;         % Show energy conservation check

% Figure 4: Detailed Thickness Analysis Controls
PLOT_CONFIG.Fig4.Enable = true;                          % Enable/disable entire figure
PLOT_CONFIG.Fig4.SpecificEnergies = [200, 400, 600, 1000]; % Specific energies to analyze [eV]
PLOT_CONFIG.Fig4.ThicknessRange = 'all';                % 'all' or [min, max] nm
PLOT_CONFIG.Fig4.ShowContours = true;                   % Show contour plot
PLOT_CONFIG.Fig4.ContourLevels = 20;                    % Number of contour levels

% General plot settings
PLOT_CONFIG.General.LineWidth = 1.5;                    % Line width for plots
PLOT_CONFIG.General.MarkerSize = 8;                     % Marker size
PLOT_CONFIG.General.FontSize = 11;                      % Font size for labels
PLOT_CONFIG.General.GridOn = true;                      % Show grid on plots
PLOT_CONFIG.General.ColorMap = 'jet';                   % Colormap: 'jet', 'hot', 'cool', 'parula', etc.

% Display configuration
fprintf('=== PLOT CONFIGURATION ===\n');
fprintf('Analyzing diffraction order m = %d\n', DIFFRACTION_ORDER);
fprintf('Angular normalization: %s\n', string(APPLY_ANGULAR_NORMALIZATION));

% Polarization string
if POLARIZATION == 0
    pol_string = 'TE (s-pol)';
elseif POLARIZATION == 1
    pol_string = 'TM (p-pol)';
else
    pol_string = 'Unpolarized';
end
fprintf('Polarization: %s\n', pol_string);

fprintf('Enabled figures: ');
figs_enabled = [];
if PLOT_CONFIG.Fig1.Enable, figs_enabled = [figs_enabled, 1]; end
if PLOT_CONFIG.Fig2.Enable, figs_enabled = [figs_enabled, 2]; end
if PLOT_CONFIG.Fig3.Enable, figs_enabled = [figs_enabled, 3]; end
if PLOT_CONFIG.Fig4.Enable, figs_enabled = [figs_enabled, 4]; end
fprintf('%d ', figs_enabled);
fprintf('\n\n');

%% =================== Folder Setup ===================
MAIN_DIR = fileparts(mfilename('fullpath'));
DATA_DIR = fullfile(MAIN_DIR, 'data');
OUT_DIR = fullfile(MAIN_DIR, 'output');

if ~exist(DATA_DIR, 'dir'), mkdir(DATA_DIR); end
if ~exist(OUT_DIR, 'dir'), mkdir(OUT_DIR); end

%% =================== Line Grating Parameters ===================
pitch_nm = 100;                 % grating pitch [nm]
CD_nm = 0.001;                      % critical dimension (line width) [nm]
pitch_m = pitch_nm * 1e-9;      % [m]
CD_m = (1-CD_nm) * 1e-9;             % [m]
fill_factor = CD_m / pitch_m;   % fraction of period occupied by the line

fprintf('Grating parameters:\n');
fprintf('  Pitch: %.1f nm, CD: %.1f nm, Fill factor: %.2f\n\n', pitch_nm, CD_nm, fill_factor);

%% =================== Energy grid & wavelength ===================
Es_eV = linspace(100, 1000, 201);
lambdas_m = 1.2398e-06 ./ Es_eV;
lambdas_nm = lambdas_m * 1e9;

%% =================== Incidence angle ===================
alpha_deg = 0;
alpha_rad = deg2rad(alpha_deg);

%% =================== Au optical constants ===================
au_data_path = fullfile(DATA_DIR, 'n_au.mat');  % or 'n_si.mat' if that's what you have
if ~exist(au_data_path, 'file')
    % Try alternative filename
    au_data_path = fullfile(DATA_DIR, 'n_si.mat');
    if ~exist(au_data_path, 'file')
        warning('Optical data file not found. Using default Au values.');
        n_Au_interpolated = 0.9 + 2.5i * ones(size(Es_eV));
    else
        data_au = load(au_data_path);
        if isfield(data_au, 'n_c')
            n_c_corrected = complex(real(data_au.n_c), abs(imag(data_au.n_c)));
            n_Au_interpolated = interp1(data_au.E_eV, n_c_corrected, Es_eV, 'pchip', 'extrap');
        else
            warning('Expected variable n_c not found. Using default values.');
            n_Au_interpolated = 0.9 + 2.5i * ones(size(Es_eV));
        end
    end
else
    data_au = load(au_data_path);
    if isfield(data_au, 'n_c')
        n_c_corrected = complex(real(data_au.n_c), abs(imag(data_au.n_c)));
        n_Au_interpolated = interp1(data_au.E_eV, n_c_corrected, Es_eV, 'pchip', 'extrap');
    else
        warning('Expected variable n_c not found. Using default values.');
        n_Au_interpolated = 0.9 + 2.5i * ones(size(Es_eV));
    end
end

%% =================== Calculate main order efficiency using RCWA ===================
fprintf('Calculating RCWA efficiency for %d thicknesses...\n', length(THICKNESSES_NM));

% Initialize arrays
eta_all_thicknesses = zeros(length(THICKNESSES_NM), length(lambdas_m));
max_efficiencies = zeros(length(THICKNESSES_NM), 1);
max_eff_energies = zeros(length(THICKNESSES_NM), 1);

% Progress tracking
total_calculations = length(THICKNESSES_NM) * length(lambdas_m);
calculation_counter = 0;

% Calculate efficiency for each thickness
for t_idx = 1:length(THICKNESSES_NM)
    thickness_nm = THICKNESSES_NM(t_idx);
    fprintf('  Thickness %d/%d: %d nm...', t_idx, length(THICKNESSES_NM), thickness_nm);
    
    for i = 1:numel(lambdas_m)
        calculation_counter = calculation_counter + 1;
        if mod(calculation_counter, 100) == 0
            fprintf('.');
        end
        
        % Call RCWA calculation
        [eff_orders, orders_list] = calculate_rcwa_efficiency(...
            pitch_nm, fill_factor, n_Au_interpolated(i), thickness_nm, ...
            lambdas_nm(i), alpha_deg, POLARIZATION, N_ORDERS_EXTRA);
        
        % Find the requested order in the results
        order_idx = find(orders_list == DIFFRACTION_ORDER);
        if ~isempty(order_idx)
            eta_all_thicknesses(t_idx, i) = eff_orders(order_idx);
            
            % Apply angular normalization if requested
            if APPLY_ANGULAR_NORMALIZATION
                sin_beta = sin(alpha_rad) + DIFFRACTION_ORDER * lambdas_m(i) / pitch_m;
                if abs(sin_beta) <= 1
                    beta_rad = asin(sin_beta);
                    normalization_factor = cos(beta_rad) / cos(alpha_rad);
                    eta_all_thicknesses(t_idx, i) = eta_all_thicknesses(t_idx, i) * normalization_factor;
                end
            end
        else
            eta_all_thicknesses(t_idx, i) = 0;
        end
    end
    
    [max_efficiencies(t_idx), max_idx] = max(eta_all_thicknesses(t_idx, :));
    max_eff_energies(t_idx) = Es_eV(max_idx);
    fprintf(' Done\n');
end

%% =================== FIGURE 1: Main Results ===================
if PLOT_CONFIG.Fig1.Enable
    figure('Position', [50, 50, 1200, 800]);
    set(gcf, 'Name', 'Figure 1: Main Results (RCWA)');
    
    % Filter thicknesses to plot
    thick_indices = find(ismember(THICKNESSES_NM, PLOT_CONFIG.Fig1.ThicknessesToPlot));
    if isempty(thick_indices)
        thick_indices = 1:length(THICKNESSES_NM);
    end
    colors = lines(length(thick_indices));
    
    % Energy range indices
    e_range_idx = Es_eV >= PLOT_CONFIG.Fig1.EnergyRange(1) & ...
                  Es_eV <= PLOT_CONFIG.Fig1.EnergyRange(2);
    
    % (1) Efficiency vs Energy
    subplot(2,2,1)
    hold on;
    for idx = 1:length(thick_indices)
        t_idx = thick_indices(idx);
        plot(Es_eV(e_range_idx), eta_all_thicknesses(t_idx, e_range_idx)*100, '-', ...
            'LineWidth', PLOT_CONFIG.General.LineWidth, 'Color', colors(idx,:), ...
            'DisplayName', sprintf('%d nm', THICKNESSES_NM(t_idx)));
    end
    xlabel('Photon Energy [eV]', 'FontSize', PLOT_CONFIG.General.FontSize)
    ylabel('Transmission [%]', 'FontSize', PLOT_CONFIG.General.FontSize)
    title_str = sprintf('RCWA Order m=%d', DIFFRACTION_ORDER);
    if APPLY_ANGULAR_NORMALIZATION
        title_str = [title_str, ' (Normalized)'];
    end
    title(title_str)
    legend('Location', 'best')
    if PLOT_CONFIG.General.GridOn, grid on; end
    xlim(PLOT_CONFIG.Fig1.EnergyRange)
    
    % (2) 2D efficiency map
    if PLOT_CONFIG.Fig1.ShowEfficiencyMap
        subplot(2,2,2)
        imagesc(Es_eV(e_range_idx), THICKNESSES_NM, eta_all_thicknesses(:, e_range_idx)*100)
        xlabel('Photon Energy [eV]', 'FontSize', PLOT_CONFIG.General.FontSize)
        ylabel('Thickness [nm]', 'FontSize', PLOT_CONFIG.General.FontSize)
        title('Efficiency Map [%]')
        colormap(PLOT_CONFIG.General.ColorMap)
        c = colorbar;
        caxis(PLOT_CONFIG.Fig1.ColorMapRange)
    end
    
    % (3) Maximum efficiency vs thickness
    if PLOT_CONFIG.Fig1.ShowPeakAnalysis
        subplot(2,2,3)
        plot(THICKNESSES_NM, max_efficiencies*100, 'o-', ...
            'LineWidth', PLOT_CONFIG.General.LineWidth, ...
            'MarkerSize', PLOT_CONFIG.General.MarkerSize, 'MarkerFaceColor', 'b')
        xlabel('Thickness [nm]', 'FontSize', PLOT_CONFIG.General.FontSize)
        ylabel('Maximum Transmission [%]', 'FontSize', PLOT_CONFIG.General.FontSize)
        title('Peak Efficiency vs Thickness')
        if PLOT_CONFIG.General.GridOn, grid on; end
        
        subplot(2,2,4)
        plot(THICKNESSES_NM, max_eff_energies, 's-', ...
            'LineWidth', PLOT_CONFIG.General.LineWidth, ...
            'MarkerSize', PLOT_CONFIG.General.MarkerSize, 'MarkerFaceColor', 'r')
        xlabel('Thickness [nm]', 'FontSize', PLOT_CONFIG.General.FontSize)
        ylabel('Energy at Max [eV]', 'FontSize', PLOT_CONFIG.General.FontSize)
        title('Optimal Energy vs Thickness')
        if PLOT_CONFIG.General.GridOn, grid on; end
    end
    
    sgtitle(sprintf('RCWA: %d nm pitch, %d nm CD, %s', pitch_nm, CD_nm, pol_string), ...
        'FontWeight','bold');
end

%% =================== FIGURE 2: Angular Analysis ===================
if PLOT_CONFIG.Fig2.Enable
    fprintf('Calculating angular dependence using RCWA...\n');
    
    % Setup angles
    incident_angles_deg = PLOT_CONFIG.Fig2.AngleRange(1):PLOT_CONFIG.Fig2.AngleStep:PLOT_CONFIG.Fig2.AngleRange(2);
    n_angles = length(incident_angles_deg);
    
    % Find thickness index
    [~, thick_idx] = min(abs(THICKNESSES_NM - PLOT_CONFIG.Fig2.ThicknessForAngular));
    selected_thickness = THICKNESSES_NM(thick_idx);
    
    % Calculate angular efficiency
    eta_angular = zeros(n_angles, length(lambdas_m));
    total_trans_angular = zeros(n_angles, length(lambdas_m));
    num_propagating = zeros(n_angles, length(lambdas_m));
    
    for a_idx = 1:n_angles
        if mod(a_idx, 5) == 1
            fprintf('  Angle %d/%d (%.1f deg)...\n', a_idx, n_angles, incident_angles_deg(a_idx));
        end
        
        for i = 1:numel(lambdas_m)
            [eff_orders, orders_list] = calculate_rcwa_efficiency(...
                pitch_nm, fill_factor, n_Au_interpolated(i), selected_thickness, ...
                lambdas_nm(i), incident_angles_deg(a_idx), POLARIZATION, N_ORDERS_EXTRA);
            
            % Find the requested order
            order_idx = find(orders_list == DIFFRACTION_ORDER);
            if ~isempty(order_idx)
                eta_angular(a_idx, i) = eff_orders(order_idx);
            end
            
            % Track total transmission and number of propagating orders
            total_trans_angular(a_idx, i) = sum(eff_orders);
            
            % Count propagating orders
            theta_inc_rad = deg2rad(incident_angles_deg(a_idx));
            for m_idx = 1:length(orders_list)
                m = orders_list(m_idx);
                sin_theta_out = sin(theta_inc_rad) + m * lambdas_m(i) / pitch_m;
                if abs(sin_theta_out) <= 1 && eff_orders(m_idx) > 1e-6
                    num_propagating(a_idx, i) = num_propagating(a_idx, i) + 1;
                end
            end
        end
    end
    
    figure('Position', [100, 100, 1400, 600]);
    set(gcf, 'Name', 'Figure 2: Angular Analysis (RCWA)');
    
    % (1) Efficiency vs angle for specific energies
    subplot(2,3,1)
    hold on;
    colors_e = lines(length(PLOT_CONFIG.Fig2.TestEnergies));
    for e_idx = 1:length(PLOT_CONFIG.Fig2.TestEnergies)
        [~, energy_idx] = min(abs(Es_eV - PLOT_CONFIG.Fig2.TestEnergies(e_idx)));
        
        % Plot with normalization info in legend
        if APPLY_ANGULAR_NORMALIZATION
            display_name = sprintf('%d eV (normalized)', PLOT_CONFIG.Fig2.TestEnergies(e_idx));
        else
            display_name = sprintf('%d eV', PLOT_CONFIG.Fig2.TestEnergies(e_idx));
        end
        
        plot(incident_angles_deg, eta_angular(:, energy_idx)*100, '-', ...
            'LineWidth', PLOT_CONFIG.General.LineWidth, 'Color', colors_e(e_idx,:), ...
            'DisplayName', display_name);
    end
    xlabel('Incident Angle [deg]', 'FontSize', PLOT_CONFIG.General.FontSize)
    ylabel(sprintf('Order m=%d Efficiency [%%]', DIFFRACTION_ORDER), ...
        'FontSize', PLOT_CONFIG.General.FontSize)
    title(sprintf('Angular Response (%d nm)', selected_thickness))
    legend('Location', 'best')
    if PLOT_CONFIG.General.GridOn, grid on; end
    xlim(PLOT_CONFIG.Fig2.AngleRange)
    
    % (2) Total transmission vs angle
    subplot(2,3,2)
    hold on;
    for e_idx = 1:length(PLOT_CONFIG.Fig2.TestEnergies)
        [~, energy_idx] = min(abs(Es_eV - PLOT_CONFIG.Fig2.TestEnergies(e_idx)));
        plot(incident_angles_deg, total_trans_angular(:, energy_idx)*100, '-', ...
            'LineWidth', PLOT_CONFIG.General.LineWidth, 'Color', colors_e(e_idx,:), ...
            'DisplayName', sprintf('%d eV', PLOT_CONFIG.Fig2.TestEnergies(e_idx)));
    end
    xlabel('Incident Angle [deg]', 'FontSize', PLOT_CONFIG.General.FontSize)
    ylabel('Total Transmission [%]', 'FontSize', PLOT_CONFIG.General.FontSize)
    title('Total Transmitted Power')
    legend('Location', 'best')
    if PLOT_CONFIG.General.GridOn, grid on; end
    xlim(PLOT_CONFIG.Fig2.AngleRange)
    
    % (3) Number of propagating orders
    subplot(2,3,3)
    hold on;
    for e_idx = 1:length(PLOT_CONFIG.Fig2.TestEnergies)
        [~, energy_idx] = min(abs(Es_eV - PLOT_CONFIG.Fig2.TestEnergies(e_idx)));
        plot(incident_angles_deg, num_propagating(:, energy_idx), 'o-', ...
            'LineWidth', PLOT_CONFIG.General.LineWidth, 'Color', colors_e(e_idx,:), ...
            'MarkerSize', 4, ...
            'DisplayName', sprintf('%d eV', PLOT_CONFIG.Fig2.TestEnergies(e_idx)));
    end
    xlabel('Incident Angle [deg]', 'FontSize', PLOT_CONFIG.General.FontSize)
    ylabel('Number of Orders', 'FontSize', PLOT_CONFIG.General.FontSize)
    title('Propagating Orders')
    legend('Location', 'best')
    if PLOT_CONFIG.General.GridOn, grid on; end
    xlim(PLOT_CONFIG.Fig2.AngleRange)
    
    % (4) 2D angular map for requested order
    subplot(2,3,4)
    imagesc(Es_eV, incident_angles_deg, eta_angular*100)
    xlabel('Photon Energy [eV]', 'FontSize', PLOT_CONFIG.General.FontSize)
    ylabel('Incident Angle [deg]', 'FontSize', PLOT_CONFIG.General.FontSize)
    title(sprintf('Order m=%d Efficiency Map [%%]', DIFFRACTION_ORDER))
    colormap(PLOT_CONFIG.General.ColorMap)
    colorbar
    
    % (5) 2D map of total transmission
    subplot(2,3,5)
    imagesc(Es_eV, incident_angles_deg, total_trans_angular*100)
    xlabel('Photon Energy [eV]', 'FontSize', PLOT_CONFIG.General.FontSize)
    ylabel('Incident Angle [deg]', 'FontSize', PLOT_CONFIG.General.FontSize)
    title('Total Transmission Map [%]')
    colormap(PLOT_CONFIG.General.ColorMap)
    colorbar
    
    % (6) Diffraction angle for the selected order
    subplot(2,3,6)
    hold on;
    for e_idx = 1:length(PLOT_CONFIG.Fig2.TestEnergies)
        [~, energy_idx] = min(abs(Es_eV - PLOT_CONFIG.Fig2.TestEnergies(e_idx)));
        
        diff_angles = zeros(size(incident_angles_deg));
        for a_idx = 1:length(incident_angles_deg)
            sin_out = sin(deg2rad(incident_angles_deg(a_idx))) + ...
                     DIFFRACTION_ORDER * lambdas_m(energy_idx) / pitch_m;
            if abs(sin_out) <= 1
                diff_angles(a_idx) = rad2deg(asin(sin_out));
            else
                diff_angles(a_idx) = NaN;
            end
        end
        
        valid = ~isnan(diff_angles);
        if any(valid)
            plot(incident_angles_deg(valid), diff_angles(valid), '-', ...
                'LineWidth', PLOT_CONFIG.General.LineWidth, 'Color', colors_e(e_idx,:), ...
                'DisplayName', sprintf('%d eV', PLOT_CONFIG.Fig2.TestEnergies(e_idx)));
        end
    end
    xlabel('Incident Angle [deg]', 'FontSize', PLOT_CONFIG.General.FontSize)
    ylabel('Diffraction Angle [deg]', 'FontSize', PLOT_CONFIG.General.FontSize)
    title(sprintf('Output Angle for Order m=%d', DIFFRACTION_ORDER))
    legend('Location', 'best')
    if PLOT_CONFIG.General.GridOn, grid on; end
    xlim(PLOT_CONFIG.Fig2.AngleRange)
    
    sgtitle(sprintf('Angular Analysis - Order m=%d, %d nm thickness, Normalization: %s', ...
        DIFFRACTION_ORDER, selected_thickness, string(APPLY_ANGULAR_NORMALIZATION)), 'FontWeight','bold');
end

%% =================== FIGURE 3: Multi-Order Comparison ===================
if PLOT_CONFIG.Fig3.Enable
    fprintf('Calculating multi-order comparison using RCWA...\n');
    
    % Find thickness index
    [~, thick_idx] = min(abs(THICKNESSES_NM - PLOT_CONFIG.Fig3.ThicknessForOrders));
    selected_thickness = THICKNESSES_NM(thick_idx);
    
    % Energy range indices
    e_range_idx = Es_eV >= PLOT_CONFIG.Fig3.EnergyRange(1) & ...
                  Es_eV <= PLOT_CONFIG.Fig3.EnergyRange(2);
    
    % Calculate efficiency for each order
    n_orders = length(PLOT_CONFIG.Fig3.Orders);
    eta_orders = zeros(n_orders, length(lambdas_m));
    transmission_angles = zeros(n_orders, length(lambdas_m));
    total_transmission = zeros(size(lambdas_m));
    
    for i = 1:numel(lambdas_m)
        if mod(i, 20) == 0
            fprintf('.');
        end
        
        [eff_orders, orders_list] = calculate_rcwa_efficiency(...
            pitch_nm, fill_factor, n_Au_interpolated(i), selected_thickness, ...
            lambdas_nm(i), alpha_deg, POLARIZATION, N_ORDERS_EXTRA);
        
        % Sum total transmission
        total_transmission(i) = sum(eff_orders);
        
        for o_idx = 1:n_orders
            order = PLOT_CONFIG.Fig3.Orders(o_idx);
            order_list_idx = find(orders_list == order);
            
            if ~isempty(order_list_idx)
                eta_orders(o_idx, i) = eff_orders(order_list_idx);
                
                % Calculate transmission angle
                sin_beta = sin(alpha_rad) + order * lambdas_m(i) / pitch_m;
                if abs(sin_beta) <= 1
                    transmission_angles(o_idx, i) = rad2deg(asin(sin_beta));
                    
                    if APPLY_ANGULAR_NORMALIZATION
                        beta_rad = asin(sin_beta);
                        normalization_factor = cos(beta_rad) / cos(alpha_rad);
                        eta_orders(o_idx, i) = eta_orders(o_idx, i) * normalization_factor;
                    end
                else
                    transmission_angles(o_idx, i) = NaN;
                end
            else
                eta_orders(o_idx, i) = 0;
                transmission_angles(o_idx, i) = NaN;
            end
        end
    end
    fprintf(' Done\n');
    
    figure('Position', [150, 150, 1400, 500]);
    set(gcf, 'Name', 'Figure 3: Multi-Order Comparison (RCWA)');
    
    % Adjust subplot layout
    if PLOT_CONFIG.Fig3.ShowEnergyConservation
        subplot(1,3,1)
    else
        subplot(1,2,1)
    end
    
    % (1) Efficiency vs energy
    hold on;
    colors_o = lines(n_orders);
    for o_idx = 1:n_orders
        plot(Es_eV(e_range_idx), eta_orders(o_idx, e_range_idx)*100, '-', ...
            'LineWidth', PLOT_CONFIG.General.LineWidth, 'Color', colors_o(o_idx,:), ...
            'DisplayName', sprintf('m = %d', PLOT_CONFIG.Fig3.Orders(o_idx)));
    end
    xlabel('Photon Energy [eV]', 'FontSize', PLOT_CONFIG.General.FontSize)
    ylabel('Transmission [%]', 'FontSize', PLOT_CONFIG.General.FontSize)
    title(sprintf('RCWA Multi-Order (%d nm)', selected_thickness))
    legend('Location', 'best')
    if PLOT_CONFIG.General.GridOn, grid on; end
    xlim(PLOT_CONFIG.Fig3.EnergyRange)
    
    % (2) Transmission angles
    if PLOT_CONFIG.Fig3.ShowTransmissionAngles
        if PLOT_CONFIG.Fig3.ShowEnergyConservation
            subplot(1,3,2)
        else
            subplot(1,2,2)
        end
        hold on;
        for o_idx = 1:n_orders
            valid_idx = ~isnan(transmission_angles(o_idx, :)) & e_range_idx;
            if any(valid_idx)
                plot(Es_eV(valid_idx), transmission_angles(o_idx, valid_idx), '-', ...
                    'LineWidth', PLOT_CONFIG.General.LineWidth, 'Color', colors_o(o_idx,:), ...
                    'DisplayName', sprintf('m = %d', PLOT_CONFIG.Fig3.Orders(o_idx)));
            end
        end
        xlabel('Photon Energy [eV]', 'FontSize', PLOT_CONFIG.General.FontSize)
        ylabel('Transmission Angle [deg]', 'FontSize', PLOT_CONFIG.General.FontSize)
        title('Diffraction Angles')
        legend('Location', 'best')
        if PLOT_CONFIG.General.GridOn, grid on; end
        xlim(PLOT_CONFIG.Fig3.EnergyRange)
        yline(0, 'k--', 'Alpha', 0.5);
    end
    
    % (3) Energy conservation
    if PLOT_CONFIG.Fig3.ShowEnergyConservation
        subplot(1,3,3)
        plot(Es_eV(e_range_idx), total_transmission(e_range_idx)*100, 'k-', ...
            'LineWidth', PLOT_CONFIG.General.LineWidth)
        xlabel('Photon Energy [eV]', 'FontSize', PLOT_CONFIG.General.FontSize)
        ylabel('Total Transmission [%]', 'FontSize', PLOT_CONFIG.General.FontSize)
        title('Energy Conservation Check')
        if PLOT_CONFIG.General.GridOn, grid on; end
        xlim(PLOT_CONFIG.Fig3.EnergyRange)
        ylim([0, 105])
        yline(100, 'r--', 'LineWidth', 1);
        
        max_total = max(total_transmission);
        if max_total > 1.01
            text(mean(PLOT_CONFIG.Fig3.EnergyRange), 102, ...
                sprintf('Max: %.1f%%', max_total*100), ...
                'Color', 'red', 'FontWeight', 'bold', 'HorizontalAlignment', 'center');
        end
    end
    
    sgtitle(sprintf('RCWA Multi-Order Analysis - %d nm thickness', selected_thickness), 'FontWeight','bold');
end

%% =================== FIGURE 4: Detailed Thickness Analysis ===================
if PLOT_CONFIG.Fig4.Enable
    fprintf('Creating detailed thickness analysis...\n');
    
    figure('Position', [200, 200, 1200, 500]);
    set(gcf, 'Name', 'Figure 4: Detailed Thickness Analysis (RCWA)');
    
    % (1) Efficiency at specific energies
    subplot(1,2,1)
    hold on;
    colors_se = lines(length(PLOT_CONFIG.Fig4.SpecificEnergies));
    
    % Determine thickness range
    if ischar(PLOT_CONFIG.Fig4.ThicknessRange) && strcmpi(PLOT_CONFIG.Fig4.ThicknessRange, 'all')
        thick_plot_idx = 1:length(THICKNESSES_NM);
    else
        thick_plot_idx = find(THICKNESSES_NM >= PLOT_CONFIG.Fig4.ThicknessRange(1) & ...
                              THICKNESSES_NM <= PLOT_CONFIG.Fig4.ThicknessRange(2));
    end
    
    for e_idx = 1:length(PLOT_CONFIG.Fig4.SpecificEnergies)
        [~, energy_idx] = min(abs(Es_eV - PLOT_CONFIG.Fig4.SpecificEnergies(e_idx)));
        plot(THICKNESSES_NM(thick_plot_idx), ...
             eta_all_thicknesses(thick_plot_idx, energy_idx)*100, 'o-', ...
            'LineWidth', PLOT_CONFIG.General.LineWidth, ...
            'MarkerSize', PLOT_CONFIG.General.MarkerSize-2, ...
            'Color', colors_se(e_idx,:), ...
            'DisplayName', sprintf('%d eV', PLOT_CONFIG.Fig4.SpecificEnergies(e_idx)));
    end
    xlabel('Thickness [nm]', 'FontSize', PLOT_CONFIG.General.FontSize)
    ylabel('Transmission [%]', 'FontSize', PLOT_CONFIG.General.FontSize)
    title('RCWA Efficiency at Specific Energies')
    legend('Location', 'best')
    if PLOT_CONFIG.General.GridOn, grid on; end
    
    % (2) Contour plot
    if PLOT_CONFIG.Fig4.ShowContours
        subplot(1,2,2)
        contourf(Es_eV, THICKNESSES_NM(thick_plot_idx), ...
                eta_all_thicknesses(thick_plot_idx, :)*100, ...
                PLOT_CONFIG.Fig4.ContourLevels)
        xlabel('Photon Energy [eV]', 'FontSize', PLOT_CONFIG.General.FontSize)
        ylabel('Thickness [nm]', 'FontSize', PLOT_CONFIG.General.FontSize)
        title('Efficiency Contours [%]')
        colormap(PLOT_CONFIG.General.ColorMap)
        colorbar
        hold on;
        % Mark maximum points
        for t_idx = thick_plot_idx
            plot(max_eff_energies(t_idx), THICKNESSES_NM(t_idx), 'r*', ...
                'MarkerSize', PLOT_CONFIG.General.MarkerSize);
        end
    end
    
    sgtitle('RCWA Detailed Thickness Analysis', 'FontWeight','bold');
end

%% =================== Summary ===================
fprintf('\n=== SUMMARY (RCWA) ===\n');
fprintf('Configuration: %d nm pitch, %d nm CD, Order m=%d\n', pitch_nm, CD_nm, DIFFRACTION_ORDER);
fprintf('Polarization: %s\n', pol_string);
fprintf('Normalization: %s\n\n', string(APPLY_ANGULAR_NORMALIZATION));

fprintf('%-12s %-15s %-15s\n', 'Thickness', 'Max Eff [%]', 'Energy [eV]');
fprintf('%s\n', repmat('-', 45, 1));

for t_idx = 1:length(THICKNESSES_NM)
    fprintf('%-12d %-15.2f %-15.1f\n', ...
        THICKNESSES_NM(t_idx), ...
        max_efficiencies(t_idx)*100, ...
        max_eff_energies(t_idx));
end

[overall_max, optimal_idx] = max(max_efficiencies);
fprintf('\nOptimal: %d nm → %.2f%% at %.1f eV\n', ...
    THICKNESSES_NM(optimal_idx), overall_max*100, max_eff_energies(optimal_idx));

%% =================== Export Results ===================
output_filename = fullfile(OUT_DIR, sprintf('rcwa_results_m%d_norm%d_%s.csv', ...
    DIFFRACTION_ORDER, APPLY_ANGULAR_NORMALIZATION, datestr(now, 'yyyymmdd_HHMMSS')));
fid = fopen(output_filename, 'w');
fprintf(fid, 'Thickness_nm,Max_Efficiency_percent,Energy_at_Max_eV\n');
for t_idx = 1:length(THICKNESSES_NM)
    fprintf(fid, '%d,%.4f,%.2f\n', ...
        THICKNESSES_NM(t_idx), ...
        max_efficiencies(t_idx)*100, ...
        max_eff_energies(t_idx));
end
fclose(fid);
fprintf('\nResults saved to: %s\n', output_filename);

%% =================== Helper Functions ===================

function [eff_trans, orders] = calculate_rcwa_efficiency(pitch_nm, fill_factor, n_material, thickness_nm, lambda_nm, theta_deg, polarization, n_extra)
    % RCWA calculation using Reticolo v10 for 1D binary line grating
    % WITH proper angular normalization
    
    % Initialize Reticolo
    retio;
    
    % Use nanometers as unit
    LD = lambda_nm;
    D = pitch_nm;
    
    % Calculate the maximum possible propagating order for oblique incidence
    max_order_theoretical = floor(D/LD * (1 + abs(sin(theta_deg*pi/180))));
    
    % Ensure we have enough orders for convergence at oblique angles
    nn = max([max_order_theoretical + 10, 40, ceil(4*D/LD)]) + n_extra;
    
    % Incident angle
    theta_rad = theta_deg * pi/180;
    beta0 = sin(theta_rad);
    
    % Define the textures
    line_width = fill_factor * D;
    x_left = -line_width/2;
    x_right = line_width/2;
    
    textures = cell(1, 4);
    textures{1} = 1;  % Superstrate (air)
    
    if fill_factor < 0.999  % Binary grating
        x_positions = [-D/2, x_left, x_right];
        n_values = [1, n_material, 1];
        textures{2} = {x_positions, n_values};
    else
        textures{2} = n_material;  % Uniform layer
    end
    
    textures{3} = n_material;  % Reference
    textures{4} = 1;  % Substrate (air)
    
    % Calculate for appropriate polarization
    if polarization == 0 || polarization == 0.5
        % TE polarization
        pol = 1;
        parm = res0(pol);
        parm.not_io = 1;
        parm.res1.champ = 0;
        
        aa = res1(LD, D, textures, nn, beta0, parm);
        profil = {[0, thickness_nm, 0], [1, 2, 4]};
        ef = res2(aa, profil, parm);
        
        eff_trans_te = ef.inc_top_transmitted.efficiency(:);
        
        % Determine actual orders returned by Reticolo
        n_orders_te = length(eff_trans_te);
        if n_orders_te == 2*nn+1
            orders_te = -nn:nn;
        else
            % Reticolo might return fewer orders
            nn_actual = (n_orders_te - 1) / 2;
            orders_te = -nn_actual:nn_actual;
        end
        
        % Apply angular normalization if requested
        if evalin('base', 'exist(''APPLY_ANGULAR_NORMALIZATION'',''var'')') && ...
           evalin('base', 'APPLY_ANGULAR_NORMALIZATION')
            eff_trans_te = apply_angular_normalization(eff_trans_te, orders_te, ...
                LD, D, theta_rad);
        end
    end
    
    if polarization == 1 || polarization == 0.5
        % TM polarization
        pol = -1;
        parm = res0(pol);
        parm.not_io = 1;
        parm.res1.champ = 0;
        
        aa = res1(LD, D, textures, nn, beta0, parm);
        profil = {[0, thickness_nm, 0], [1, 2, 4]};
        ef = res2(aa, profil, parm);
        
        eff_trans_tm = ef.inc_top_transmitted.efficiency(:);
        
        % Determine actual orders returned
        n_orders_tm = length(eff_trans_tm);
        if n_orders_tm == 2*nn+1
            orders_tm = -nn:nn;
        else
            nn_actual = (n_orders_tm - 1) / 2;
            orders_tm = -nn_actual:nn_actual;
        end
        
        % Apply angular normalization if requested
        if evalin('base', 'exist(''APPLY_ANGULAR_NORMALIZATION'',''var'')') && ...
           evalin('base', 'APPLY_ANGULAR_NORMALIZATION')
            eff_trans_tm = apply_angular_normalization(eff_trans_tm, orders_tm, ...
                LD, D, theta_rad);
        end
    end
    
    % Combine results
    if polarization == 0
        eff_trans = eff_trans_te;
        orders = orders_te;
    elseif polarization == 1
        eff_trans = eff_trans_tm;
        orders = orders_tm;
    else  % Unpolarized
        % Make sure arrays are same size
        if length(eff_trans_te) == length(eff_trans_tm)
            eff_trans = (eff_trans_te + eff_trans_tm) / 2;
            orders = orders_te;
        else
            % Handle different sizes by using the smaller set
            n_min = min(length(eff_trans_te), length(eff_trans_tm));
            center_te = (length(eff_trans_te) + 1) / 2;
            center_tm = (length(eff_trans_tm) + 1) / 2;
            idx_range = (1:n_min) - ceil(n_min/2);
            
            eff_te_subset = eff_trans_te(center_te + idx_range);
            eff_tm_subset = eff_trans_tm(center_tm + idx_range);
            eff_trans = (eff_te_subset + eff_tm_subset) / 2;
            
            nn_actual = (n_min - 1) / 2;
            orders = -nn_actual:nn_actual;
        end
    end
    
    % Clean up results
    eff_trans = real(eff_trans);
    eff_trans = max(0, eff_trans);  % Don't cap at 1 if using normalization
    eff_trans = eff_trans(:);
end

function eff_normalized = apply_angular_normalization(eff, orders, lambda_nm, period_nm, theta_inc_rad)
    % Apply cos(theta_out)/cos(theta_in) normalization to efficiencies
    % Now properly handles the actual orders array
    
    % Initialize with same size as input
    eff_normalized = zeros(size(eff));
    cos_theta_inc = cos(theta_inc_rad);
    
    % Avoid division by zero at grazing incidence
    if abs(cos_theta_inc) < 1e-10
        eff_normalized = eff;
        return;
    end
    
    % Make sure orders and eff have same length
    if length(orders) ~= length(eff)
        warning('Size mismatch between orders and efficiencies');
        eff_normalized = eff;
        return;
    end
    
    for idx = 1:length(orders)
        m = orders(idx);
        
        % Calculate diffraction angle for this order
        sin_theta_out = sin(theta_inc_rad) + m * lambda_nm / period_nm;
        
        % Check if this order propagates
        if abs(sin_theta_out) <= 1
            cos_theta_out = sqrt(1 - sin_theta_out^2);
            
            % Apply normalization factor
            normalization = cos_theta_out / cos_theta_inc;
            eff_normalized(idx) = eff(idx) * normalization;
        else
            % Evanescent order - no transmission
            eff_normalized(idx) = 0;
        end
    end
end