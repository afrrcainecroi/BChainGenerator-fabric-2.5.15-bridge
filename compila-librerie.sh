DEBUG="DEBUG"
DEBUG="RELEASE"
if [[ "$1" == "1" ]]
then
	pushd /volume1/sources/NEW_DEVS/LISP/mtfa_libraries
	make clean
	make $DEBUG=1 -j24
	echo Ora il test di correttezza
	make $DEBUG=1 -j24
	popd
fi


if [[ "$1" == "2" ]]
then
	pushd /volume1/sources/NEW_DEVS/LISP/va
	make clean
	make $DEBUG=1 -j24
	make $DEBUG=1 -j24
	echo Ora il test di correttezza
	make $DEBUG=1 -j24
	popd
fi


if [[ "$1" == "3" ]]
then
	pushd /volume1/sources/NEW_DEVS/LISP/guile-development
	make clean
	make $DEBUG=1 -j24
	echo Ora il test di correttezza
	make $DEBUG=1 -j24
	popd
fi


