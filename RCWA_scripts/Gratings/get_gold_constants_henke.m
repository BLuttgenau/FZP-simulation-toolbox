function [n, k] = get_gold_constants_henke(energy_eV)
    % Gold optical constants from Henke tables
    % For X-rays: n = 1 - delta, k = beta
    % where delta and beta are small positive numbers
    
    % These are approximate fits to Henke data for Au
    % For production code, load actual tabulated data
    
    wavelength_nm = 1239.84197 / energy_eV;
    
    % Energy-dependent atomic scattering factors
    if energy_eV < 300
        f1 = 79 - 5 * (energy_eV/100)^0.5;  % Real part
        f2 = 60 * (300/energy_eV)^2.5;       % Imaginary part
    elseif energy_eV < 500
        f1 = 79 - 8 * (energy_eV/200)^0.5;
        f2 = 40 * (500/energy_eV)^2.3;
    elseif energy_eV < 800
        f1 = 79 - 10 * (energy_eV/300)^0.5;
        f2 = 25 * (800/energy_eV)^2.2;
    else
        f1 = 79 - 12 * (energy_eV/400)^0.5;
        f2 = 15 * (1000/energy_eV)^2.0;
    end
    
    % Classical electron radius (in cm)
    r_e = 2.818e-13;  % cm
    
    % Gold parameters
    rho = 19.3;  % g/cm^3
    A = 197;     % g/mol
    N_A = 6.022e23;  %Avogadro's number
    
    % Number density (atoms/cm^3)
    n_atom = rho * N_A / A;
    
    % Calculate delta and beta
    lambda_cm = wavelength_nm * 1e-7;  %Convert nm to cm
    
    delta = (n_atom * r_e * lambda_cm^2 / (2*pi)) * f1;
    beta = (n_atom * r_e * lambda_cm^2 / (2*pi)) * f2;
    
    % Return complex refractive index
    n = 1 - delta;
    k = beta;
end