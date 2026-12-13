/* CAPITA Policy Modules/11 Tax.sas, macro MedLevPsn */
%MACRO MedLevPsn( psn ) ;

    * Assign person level flag and relevant parameters - for non-SAPTO or SAPTO person (Sec 7 of the MLA 1986) ;

    %IF &psn IN ( r , s ) %THEN %DO ;       * For reference or spouse ;

        * Non-SAPTO person ;

        IF SaptoA&psn <= 0 THEN DO ;

            * Assign Threshold Amount is the effective tax free threshold ;
            MedLevThr1Psn&psn = MedLevSingThr ;

            * Assign Phase-In Limit. It is derived from the Threshold Amount (Medicare levy is levied at the full rate after this point) ;
            MedLevThr2Psn&psn = MedLevShdInRate * MedLevThr1Psn&psn / ( MedLevShdInRate - MedLevRate ) ;

            * Assign person level Medicare levy liability flag. Person level liability may be modified by family level reduction ;
            IF TaxIncA&psn > MedLevThr1Psn&psn THEN MedLevType&psn = 'STANDARD' ;         

        END ;

        * SAPTO person ;

        ELSE IF SaptoA&psn > 0 THEN DO ;

            * Assign Threshold Amount ;
            MedLevThr1Psn&psn = MedLevSaptoThr ;

            * Assign Phase-In Limit. It is derived from the Threshold Amount (Medicare levy is levied at the full rate after this point) ;
            MedLevThr2Psn&psn = MedLevShdInRate * MedLevThr1Psn&psn / ( MedLevShdInRate - MedLevRate ) ;

            * Assign person level Medicare levy liability flag. Person level liability may be modified by family level reduction ;
            IF TaxIncA&psn > MedLevThr1Psn&psn THEN MedLevType&psn = 'SENIOR' ;         

        END ;

    %END ;

    %ELSE %IF &psn IN ( 1 , 2 , 3 , 4 ) %THEN %DO ;       * For dependants ;

        * Assign Threshold Amount is the effective tax free threshold ;
        MedLevThr1Psn&psn = MedLevSingThr ;

        * Assign Phase-In Limit. It is derived from the Threshold Amount (Medicare levy is levied at the full rate after this point) ;
        MedLevThr2Psn&psn = MedLevShdInRate * MedLevThr1Psn&psn / ( MedLevShdInRate - MedLevRate ) ;

        * Assign person level Medicare levy liability flag. Person level liability may be modified by family level reduction ;
        IF TaxIncA&psn > MedLevThr1Psn&psn THEN MedLevType&psn = 'STANDARD' ;         

    %END ;

    * Calculate the Medicare levy amount at the person level ;
    IF MedLevType&psn IN ( 'STANDARD' , 'SENIOR' ) THEN DO ;
       
        IF TaxIncA&psn <= MedLevThr2Psn&psn THEN MedLevA&psn = MedLevShdInRate * ( TaxIncA&psn - MedLevThr1Psn&psn ) ;

        ELSE IF TaxIncA&psn > MedLevThr2Psn&psn THEN MedLevA&psn = MedLevRate * TaxIncA&psn ;

    END ;

%MEND MedLevPsn ;

/* Caller: reference (r) and spouse (s) Medicare levy for a handful of taxable incomes, one of them a SAPTO recipient */
DATA Params ;
    MedLevSingThr = 22398 ; MedLevSaptoThr = 35418 ;
    MedLevShdInRate = 0.1 ; MedLevRate = 0.02 ;
RUN ;

DATA Person ;
    INPUT PersonId TaxIncAr SaptoAr TaxIncAs SaptoAs ;
    DATALINES ;
1 15000 0 10000 0
2 22398 0 30000 0
3 24000 0 24000 0
4 80000 0 45000 0
5 30000 1500 28000 0
6 40000 800 90000 0
;
RUN ;

DATA MedLev ;
    IF _N_ = 1 THEN SET Params ;
    SET Person ;
    LENGTH MedLevTyper MedLevTypes $ 8 ;
    %MedLevPsn( r )
    %MedLevPsn( s )
    KEEP PersonId TaxIncAr MedLevTyper MedLevAr TaxIncAs MedLevTypes MedLevAs ;
RUN ;

PROC PRINT DATA = MedLev NOOBS ;
RUN ;
