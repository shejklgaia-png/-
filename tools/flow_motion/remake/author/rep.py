import pickle as pk,sys,flow
D=pk.load(open(sys.argv[1],'rb')); flow.report([(n,)+tuple(D[n][:3]) for n in D if n in flow.CL])
