/* Caller for CAPITA's TaxArray, GrossTax and Lito macros (Policy Modules/11 Tax.sas), with a small parameter and person dataset */
%LET Duration = A ;
%LET Year = 2019 ;
%LET Quarter = Jun ;

%MACRO TaxArray( ) ;

    * The size of these arrays are determined dynamically by the number of array elements read in 
      and there is no limit to the number of tax parameters allowed ;

    * This array holds all tax thresholds (that is all variables with a TaxThr prefix are assigned to this array) ;

    ARRAY TaxThr{ * } TaxThr: ;     * Eg TaxThr1 is the first tax threshold at $18,200 for 2013/14 ;     

    * This array holds all tax rates (that is all variables with a TaxRate prefix are assigned to this array);

    ARRAY TaxRate{ * } TaxRate: ;     

    * This array calculates cumulative tax up to current tax threshold. Eg, CumTax2  = CumTax1 + TaxRate1 * ( TaxThr2 - TaxThr1 ) ;

    * This array holds all cumulative tax amounts ;
    ARRAY CumTax{ 10 } ;    
 
    IF _N_ = 1 THEN DO ;

        * Counts the number of TaxRate parameters in the TaxRate array ;
        NumRates = DIM( TaxRate ) ;     
        
        * Check number of array variables assigned are consistent in case unwanted variables with the same prefixes are also read in ;
        IF NumRates NE DIM( TaxThr ) THEN PUT "ERROR: NUMBER OF TAX THRESHOLDS NOT EQUAL TO TAX RATES" ;

        * First cumulative tax amount is 0 ;
        CumTax{ 1 } = 0 ;       

        * Calculate remaining cumulative tax amounts ;
        DO i = 2 TO NumRates ;        

            CumTax{ i } = CumTax{ i - 1 } + TaxRate{ i - 1 } * ( TaxThr{ i } - TaxThr{ i - 1 } ) ;

        END ;

        * Initialise unused CumTax variables ;
        DO i = NumRates + 1 TO 10 ;        

            CumTax{ i } = 0 ;

        END ;

    END ;

    RETAIN CumTax: ;

    DROP i ;

%MEND TaxArray ;

**********************************************************************************
*   Macro:   GrossTax                                                            *
*   Purpose: Calculates gross tax by applying marginal tax rates to taxable      *
*            income.                                                             *
*********************************************************************************;;

%MACRO GrossTax( psn ) ;

    * If taxable income is less or equal to tax free threshold ;

    IF TaxIncA&psn <= TaxThr1 THEN DO ;

        GrossIncTaxA&psn = 0 ;

        MTR&psn = 0 ;

    END ;

    * Else if taxable income is less or equal to top income threshold ;

    ELSE IF TaxIncA&psn <= TaxThr{ NumTaxBrkt } THEN DO i = 1 TO NumTaxBrkt - 1 ;

        IF TaxThr{ i } < TaxIncA&psn <= TaxThr{ i + 1 } THEN DO ;

            GrossIncTaxA&psn = CumTax{ i } + TaxRate{ i } * ( TaxIncA&psn - TaxThr{ i } ) ;
        
            MTR&psn = TaxRate{ i } ;

        END ;

    END ;

    * Else if taxable income is greater than top income threshold ;

    ELSE IF TaxIncA&psn > TaxThr{ NumTaxBrkt } THEN DO ;
        
        GrossIncTaxA&psn = CumTax{ NumTaxBrkt } + TaxRate{ NumTaxBrkt } * ( TaxIncA&psn - TaxThr{ NumTaxBrkt } ) ;

        MTR&psn = TaxRate{ NumTaxBrkt } ;

    END ;

%MEND GrossTax ;

%MACRO Lito( psn ) ;


*/ IJP change from 2022 to 2020 as LITO increases after 2020 due to bring-forward */;

%IF ( &Duration = A AND ( &Year < 2020 ) ) 
	OR ( &Duration = Q AND &Year < 2020)
	OR ( &Duration = Q AND &Year = 2020 AND ( ( &Quarter = Mar ) OR ( &Quarter = Jun ) ) )
	%THEN %DO ;


    * Else if taxable income is less than or equal to the Lito threshold ;
    IF TaxIncA&psn <= LitoThr1 THEN LitoA&psn = LitoMax ;

    * Else if taxable income is greater than the Lito threshold ;
    ELSE IF TaxIncA&psn > LitoThr1 THEN LitoA&psn = MAX( 0 , LitoMax - LitoTpr1 * ( TaxIncA&psn - LitoThr1 ) ) ;

    * Eligibility flag for Lito (Subsec 159N (1) of the ITAA 1936) ;             
    IF LitoA&psn > 0 THEN LitoFlag&psn = 1 ;
%END;


%ELSE %DO;


    * Else if taxable income is less than or equal to the Lito threshold ;
    IF TaxIncA&psn <= LitoThr1 THEN LitoA&psn = LitoMax ;

    * Else if taxable income is greater tham the Lito threshold ;
    ELSE IF TaxIncA&psn <= LitoThr2 THEN LitoA&psn = MAX( 0 , LitoMax - LitoTpr1 * ( TaxIncA&psn - LitoThr1 ) ) ;

	* Else if taxable income is greater than the Lito threshold ;
    ELSE IF TaxIncA&psn > LitoThr2 THEN LitoA&psn = MAX( 0 , LitoMax - LitoTpr2 * ( TaxIncA&psn - LitoThr2 )- LitoTpr1 * ( LitoThr2 - LitoThr1 ) ) ;

    * Eligibility flag for Lito (Subsec 159N (1) of the ITAA 1936) ;             
    IF LitoA&psn > 0 THEN LitoFlag&psn = 1 ;

%END ; 

%MEND Lito ;

DATA Params ;
    TaxThr1 = 18200 ; TaxThr2 = 37000 ; TaxThr3 = 90000 ; TaxThr4 = 180000 ;
    TaxRate1 = 0.19 ; TaxRate2 = 0.325 ; TaxRate3 = 0.37 ; TaxRate4 = 0.45 ;
    NumTaxBrkt = 4 ;
    LitoMax = 445 ; LitoThr1 = 37000 ; LitoTpr1 = 0.015 ;
RUN ;

DATA Person ;
    INPUT PersonId TaxIncAr ;
    DATALINES ;
1 12000
2 18200
3 25000
4 37000
5 52000
6 90000
7 120000
8 200000
;
RUN ;

DATA TaxCalc ;
    IF _N_ = 1 THEN SET Params ;
    SET Person ;
    %TaxArray
    %GrossTax( r )
    %Lito( r )
    KEEP PersonId TaxIncAr GrossIncTaxAr MTRr LitoAr ;
RUN ;

PROC PRINT DATA = TaxCalc NOOBS ;
RUN ;
