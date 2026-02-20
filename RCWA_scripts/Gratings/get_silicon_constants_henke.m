function [n, k] = get_silicon_constants_henke(energy_eV)
    % Silicon optical constants from Henke tables
    
    wavelength_nm = 1239.84197 / energy_eV;
    
    % Silicon atomic scattering factors (Z=14)
    if energy_eV < 300
        f1 = 14 - 1.5 * (energy_eV/100)^0.5;
        f2 = 3 * (300/energy_eV)^2.8;
    elseif energy_eV < 600
        f1 = 14 - 2 * (energy_eV/200)^0.5;
        f2 = 1.5 * (600/energy_eV)^2.5;
    else
        f1 = 14 - 2.5 * (energy_eV/300)^0.5;
        f2 = 0.8 * (1000/energy_eV)^2.3;
    end
    
    % Classical electron radius
    r_e = 2.818e-13;  % cm
    
    % Silicon parameters
    rho = 2.33;  % g/cm^3
    A = 28.09;   % g/mol
    N_A = 6.022e23;
    
    % Number density
    n_atom = rho * N_A / A;
    
    % Calculate optical constants
    lambda_cm = wavelength_nm * 1e-7;
    
    delta = (n_atom * r_e * lambda_cm^2 / (2*pi)) * f1;
    beta = (n_atom * r_e * lambda_cm^2 / (2*pi)) * f2;
    
    n = 1 - delta;
    k = beta;
end