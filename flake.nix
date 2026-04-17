{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs = inputs:
    let
      system = "x86_64-linux";
      p = inputs.nixpkgs.legacyPackages.${system};
    in
    {
      devShells.${system}.default = p.mkShell {
        buildInputs = with p; [
          ant
          jdk
          maven
          netbeans
          scala
        ];

        JAVA_HOME="${p.jdk17}/lib/openjdk";
      };

      formatter.${system} = p.nixpkgs-fmt;
    };
}
